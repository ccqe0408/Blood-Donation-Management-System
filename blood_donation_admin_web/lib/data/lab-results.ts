import type { DonationRecord } from "./donations";
import type { DonorRecord } from "./donors";
import { dateKey } from "@/lib/dashboard/date-ranges";
import { compact } from "@/lib/utils/donor-identity";

/** One donor waiting for their first lab blood type, shown by the donation it came from. */
export interface PendingRow {
  donor: DonorRecord;
  /**
   * The donation the lab result is for: the newest one with a bag number, as
   * that is the bag the lab has; the earliest one when none has a number.
   */
  record: DonationRecord;
  /** The donor's other donations with a bag number, newest first. */
  otherBags: DonationRecord[];
}

export interface PendingGroup {
  /** The event's or appeal's id, or the day for anything else. */
  key: string;
  /** e.g. "Selayang Blood Drive · 12 Dec 2026". */
  label: string;
  /** Newest first. */
  latest: string;
  rows: PendingRow[];
}

const DAY = new Intl.DateTimeFormat("en-MY", { day: "numeric", month: "short", year: "numeric" });

/**
 * Donors who have given blood but whose blood type is still the one they
 * entered, grouped by where they gave it (event or appeal), newest first. Only
 * the first confirmation is batched here; later corrections are made on the
 * donor's page with a reason. Deactivated accounts are left out.
 */
export function pendingLabResults(donors: DonorRecord[], records: DonationRecord[], appealLabels: Map<string, string> = new Map()): PendingGroup[] {
  const firstByDonor = new Map<string, DonationRecord>();
  const bagged = new Map<string, DonationRecord[]>();
  for (const r of records) {
    if (r.status === "cancelled" || !r.userId) continue;
    if (r.bagNo) bagged.set(r.userId, [...(bagged.get(r.userId) ?? []), r]);
    const seen = firstByDonor.get(r.userId);
    if (!seen || r.donationDate < seen.donationDate) firstByDonor.set(r.userId, r);
  }
  const groups = new Map<string, PendingGroup>();
  for (const donor of donors) {
    if (donor.bloodTypeConfirmed || donor.accountStatus === "deactivated") continue;
    const [newest, ...otherBags] = (bagged.get(donor.id) ?? []).sort((a, b) => b.donationDate.localeCompare(a.donationDate));
    const record = newest ?? firstByDonor.get(donor.id);
    if (!record) continue;
    const key = record.eventId || (record.appealId ? `appeal:${record.appealId}` : `day:${dateKey(record.donationDate)}`);
    const where = record.eventId
      ? record.eventName
      : record.appealId ? appealLabels.get(record.appealId) ?? "Appeal donation" : "Other donations";
    const group = groups.get(key) ?? { key, label: `${where} · ${DAY.format(new Date(record.donationDate))}`, latest: record.donationDate, rows: [] };
    group.rows.push({ donor, record, otherBags });
    if (record.donationDate > group.latest) group.latest = record.donationDate;
    groups.set(key, group);
  }
  for (const g of groups.values()) g.rows.sort((a, b) => a.donor.fullName.localeCompare(b.donor.fullName));
  return [...groups.values()].sort((a, b) => b.latest.localeCompare(a.latest));
}

/**
 * The rows matching what was typed or scanned: a blood bag, record or blood
 * number (dashes, spaces and case ignored), or part of the donor's name. Groups
 * with no match are left out.
 */
export function searchPending(groups: PendingGroup[], text: string, numbers: Map<string, string>): PendingGroup[] {
  const q = text.trim().toLowerCase();
  const typed = compact(q);
  if (!typed) return groups;
  const matches = (r: PendingRow) =>
    [r.record, ...r.otherBags].flatMap((d) => [d.bagNo ?? "", numbers.get(d.id) ?? ""]).concat(r.donor.bloodNo)
      .some((n) => compact(n).includes(typed))
    || r.donor.fullName.toLowerCase().includes(q);
  return groups.map((g) => ({ ...g, rows: g.rows.filter(matches) })).filter((g) => g.rows.length > 0);
}
