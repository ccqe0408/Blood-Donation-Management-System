import type { DonationRecord } from "./donations";
import { URGENCY_LABELS, displayStatus, type AppealRecord } from "./appeals";
import { recordActivity } from "./audit-log";
import { derivedStatus, type EventRecord } from "./events";
import { onSiteSummary, type CheckIn } from "./on-site";
import type { DeferralRecord } from "./deferrals";
import { dateKey } from "@/lib/dashboard/date-ranges";

/**
 * Whether an ISO instant falls on a day between [from] and [to] (yyyy-mm-dd,
 * inclusive; empty means open). The day is the Malaysian one, so a donation at
 * 7 am on 1 Dec counts in December, not on 30 Nov as its UTC date would say.
 */
export function withinRange(iso: string, from: string, to: string): boolean {
  const day = dateKey(iso);
  return (!from || day >= from) && (!to || day <= to);
}

/**
 * Totals over the donations that count - a cancelled record was a mistake, not
 * a donation - split into those given at events and those for appeals, and
 * into whole blood and component donations.
 */
export function summarizeDonations(records: DonationRecord[]): {
  count: number;
  atEvents: number;
  forAppeals: number;
  wholeBlood: number;
  component: number;
  totalVolumeMl: number;
  /** Volume (ml) per blood type. */
  byBloodType: Record<string, number>;
  /** Number of donations per blood type. */
  countByBloodType: Record<string, number>;
} {
  const counted = records.filter((r) => r.status !== "cancelled");
  const byBloodType: Record<string, number> = {};
  const countByBloodType: Record<string, number> = {};
  for (const r of counted) {
    byBloodType[r.bloodType] = (byBloodType[r.bloodType] ?? 0) + r.volumeMl;
    countByBloodType[r.bloodType] = (countByBloodType[r.bloodType] ?? 0) + 1;
  }
  const forAppeals = counted.filter((r) => r.appealId).length;
  const component = counted.filter((r) => r.donationType === "component").length;
  return {
    count: counted.length,
    atEvents: counted.length - forAppeals,
    forAppeals,
    wholeBlood: counted.length - component,
    component,
    totalVolumeMl: counted.reduce((sum, r) => sum + r.volumeMl, 0),
    byBloodType,
    countByBloodType,
  };
}

/**
 * Events in a range that took place (over and not cancelled) and those still
 * to come, so a range reaching into the future does not count drives that
 * have not happened yet as held.
 */
export function eventsHeld(events: EventRecord[], now: Date = new Date()): { held: number; upcoming: number } {
  let held = 0;
  let upcoming = 0;
  for (const e of events) {
    const s = derivedStatus(e, now);
    if (s === "completed") held++;
    else if (s !== "cancelled" && s !== "voided") upcoming++;
  }
  return { held, upcoming };
}

/** What happened at one event, as its page shows it. */
export interface EventOutcome {
  booked: number;
  /** Booked or walk-in donors who came. */
  arrived: number;
  /** Donors with a counted donation. */
  donated: number;
  deferred: number;
  /** Checked in with no donation or deferral yet. */
  waiting: number;
  /** Booked donors who did not come; null until the event is over. */
  noShows: number | null;
}

/**
 * Each event's outcome from the on-site data the admin app records, counted
 * the same way as the event page (onSiteSummary). Cancelled bookings, records
 * and deferrals are left out.
 */
export function eventOutcomes(
  events: EventRecord[],
  data: {
    bookings: { userId: string; eventId: string; status: string }[];
    checkIns: CheckIn[];
    records: DonationRecord[];
    deferrals: DeferralRecord[];
  },
  now: Date = new Date(),
): Map<string, EventOutcome> {
  const byEvent = <T extends { eventId: string }>(rows: T[]) => {
    const map = new Map<string, T[]>();
    for (const r of rows) map.set(r.eventId, [...(map.get(r.eventId) ?? []), r]);
    return map;
  };
  const bookings = byEvent(data.bookings.filter((b) => b.status === "booked"));
  const checkIns = byEvent(data.checkIns);
  const records = byEvent(data.records.filter((r) => r.status !== "cancelled" && r.eventId));
  const deferrals = byEvent(data.deferrals.filter((d) => d.status === "active"));
  const outcomes = new Map<string, EventOutcome>();
  for (const e of events) {
    const s = onSiteSummary({
      bookedUserIds: new Set((bookings.get(e.id) ?? []).map((b) => b.userId)),
      checkIns: checkIns.get(e.id) ?? [],
      donatedUserIds: new Set((records.get(e.id) ?? []).map((r) => r.userId)),
      deferredUserIds: new Set((deferrals.get(e.id) ?? []).map((d) => d.userId)),
    });
    outcomes.set(e.id, {
      booked: s.booked,
      arrived: s.arrived,
      donated: s.donated,
      deferred: s.deferred,
      waiting: s.waitingUserIds.length,
      noShows: derivedStatus(e, now) === "completed" ? s.notArrived : null,
    });
  }
  return outcomes;
}

/** Deferrals in force (not cancelled) by reason, most common first. */
export function deferralsByReason(deferrals: DeferralRecord[]): [string, number][] {
  const counts = new Map<string, number>();
  for (const d of deferrals) if (d.status === "active") counts.set(d.reason, (counts.get(d.reason) ?? 0) + 1);
  return [...counts].sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]));
}

function csvEscape(value: string | number): string {
  const str = String(value);
  return /[",\n]/.test(str) ? `"${str.replace(/"/g, '""')}"` : str;
}

function toCsv(header: string[], rows: (string | number)[][]): string {
  return [header.join(","), ...rows.map((row) => row.map(csvEscape).join(","))].join("\n");
}

/** The Malaysian calendar day of an instant, as CSV dates are written. */
const day = (iso: string | null) => (iso ? dateKey(iso) : "");

/** [outcomes] from eventOutcomes; an event missing from it gets empty on-site columns. */
export function eventsToCsv(
  events: EventRecord[],
  records: DonationRecord[],
  outcomes: Map<string, EventOutcome> = new Map(),
  now: Date = new Date(),
): string {
  const header = [
    "Name", "Organizer", "Location", "Start", "End", "Status", "Booked", "Capacity",
    "Arrived", "Deferred", "No-shows", "Donations", "Volume (ml)",
  ];
  return toCsv(header, events.map((e) => {
    const { count, totalVolumeMl } = summarizeDonations(records.filter((r) => r.eventId === e.id));
    const o = outcomes.get(e.id);
    return [
      e.name, e.organizer, e.locationName, day(e.startTime), day(e.endTime), derivedStatus(e, now),
      e.currentBookings, e.maxCapacity ?? "", o?.arrived ?? "", o?.deferred ?? "", o?.noShows ?? "", count, totalVolumeMl,
    ];
  }));
}

/** [numbers] come from appealNumbers over every appeal, since [appeals] may be filtered. */
export function appealsToCsv(appeals: AppealRecord[], numbers: Map<string, string>, now: Date = new Date()): string {
  const header = ["Appeal No.", "Created", "Blood Type", "Blood Bank", "Urgency", "Units Needed", "Units Donated", "Status", "Deadline"];
  return toCsv(header, appeals.map((a) => [
    numbers.get(a.id) ?? "", day(a.createdAt), a.bloodType, a.hospital, URGENCY_LABELS[a.urgency], a.unitsNeeded, a.unitsCollected, displayStatus(a, now), day(a.expiredAt),
  ]));
}

/**
 * Deferrals as CSV; [donors] gives each donor's name and blood number,
 * [eventNames] each event's name, [adminNames] who recorded it.
 */
export function deferralsToCsv(
  deferrals: DeferralRecord[],
  donors: Map<string, { fullName: string; bloodNo: string }>,
  eventNames: Map<string, string>,
  adminNames: Map<string, string> = new Map(),
): string {
  const header = ["Date", "Donor Name", "Blood No.", "Reason", "Deferred Until", "Event", "Recorded By", "Status", "Notes"];
  return toCsv(header, deferrals.map((d) => [
    day(d.createdAt),
    donors.get(d.userId)?.fullName ?? "",
    donors.get(d.userId)?.bloodNo ?? "",
    d.reason,
    d.deferredUntil ? day(d.deferredUntil) : "Permanent",
    eventNames.get(d.eventId) ?? "",
    d.recordedBy ? adminNames.get(d.recordedBy) ?? d.recordedBy : "",
    d.status === "cancelled" ? "Cancelled" : "Active",
    d.notes ?? "",
  ]));
}

/**
 * Saves [csv] as a file. It starts with a UTF-8 byte order mark, without which
 * Excel reads the file in the old Windows code page and Chinese or Malay names
 * come out garbled.
 */
export function downloadCsv(csv: string, filename: string): void {
  const blob = new Blob(["\uFEFF" + csv], { type: "text/csv;charset=utf-8;" });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = filename;
  a.click();
  URL.revokeObjectURL(url);
  // Who took a copy of the data, when, and how much, in the activity log.
  const rows = Math.max(0, csv.trim().split("\n").length - 1);
  void recordActivity({ action: "data.export", targetType: "export", targetId: filename, targetLabel: filename, after: { rows } });
}
