// Figures for the Reports page beyond the simple totals: the donation trend,
// donor statistics, deferral rates and how well appeals worked. Every day is
// the Malaysian calendar day (dateKey), and cancelled records never count.
import { dateKey } from "@/lib/dashboard/date-ranges";
import { calculateAge } from "./donors";
import { displayStatus, URGENCY_LABELS, type AppealRecord, type AppealUrgency } from "./appeals";
import type { DonationRecord } from "./donations";
import type { DeferralRecord } from "./deferrals";

const DAY_MS = 86_400_000;
const keyToDate = (key: string) => {
  const [y, m, d] = key.split("-").map(Number);
  return new Date(y, m - 1, d);
};
const counted = (records: DonationRecord[]) => records.filter((r) => r.status !== "cancelled");

export interface TrendBucket {
  /** e.g. "1 Dec" for a week, "Dec 2026" for a month. */
  label: string;
  from: string;
  to: string;
  count: number;
}

const SHORT_DAY = new Intl.DateTimeFormat("en-MY", { day: "numeric", month: "short" });
const MONTH_YEAR = new Intl.DateTimeFormat("en-MY", { month: "short", year: "numeric" });

/**
 * Donations per bar for the trend chart: by week when the range is two months
 * or shorter, otherwise by calendar month. The range is cut at today, so a
 * period running into the future does not show empty bars that cannot fill.
 */
export function donationTrend(records: DonationRecord[], from: string, to: string, now: Date = new Date()): {
  unit: "week" | "month";
  buckets: TrendBucket[];
} {
  const today = dateKey(now);
  const end = to > today ? today : to;
  const days = Math.round((keyToDate(end).getTime() - keyToDate(from).getTime()) / DAY_MS) + 1;
  const unit = days <= 62 ? "week" : "month";
  const buckets: TrendBucket[] = [];
  if (end < from) return { unit, buckets };
  if (unit === "week") {
    for (let start = keyToDate(from); dateKey(start) <= end; start = new Date(start.getFullYear(), start.getMonth(), start.getDate() + 7)) {
      const last = new Date(start.getFullYear(), start.getMonth(), start.getDate() + 6);
      const bucketTo = dateKey(last) > end ? end : dateKey(last);
      buckets.push({ label: SHORT_DAY.format(start), from: dateKey(start), to: bucketTo, count: 0 });
    }
  } else {
    const first = keyToDate(from);
    for (let m = new Date(first.getFullYear(), first.getMonth(), 1); dateKey(m) <= end; m = new Date(m.getFullYear(), m.getMonth() + 1, 1)) {
      const monthStart = dateKey(m) < from ? from : dateKey(m);
      const monthEnd = dateKey(new Date(m.getFullYear(), m.getMonth() + 1, 0));
      buckets.push({ label: MONTH_YEAR.format(m), from: monthStart, to: monthEnd > end ? end : monthEnd, count: 0 });
    }
  }
  for (const r of counted(records)) {
    const day = dateKey(r.donationDate);
    const b = buckets.find((x) => day >= x.from && day <= x.to);
    if (b) b.count++;
  }
  return { unit, buckets };
}

/** What the donor statistics need to know about each registered donor. */
export interface DonorFacts {
  id: string;
  createdAt: string | null;
  dateOfBirth: string | null;
  race: string;
}

export const AGE_GROUPS = ["17–24", "25–34", "35–44", "45–59", "60+"] as const;

export function ageGroup(age: number | null): (typeof AGE_GROUPS)[number] | null {
  if (age === null || age < 17) return null;
  if (age <= 24) return "17–24";
  if (age <= 34) return "25–34";
  if (age <= 44) return "35–44";
  if (age <= 59) return "45–59";
  return "60+";
}

export interface DonorStats {
  /** Accounts created in the range. */
  newDonors: number;
  /** People who gave blood in the range, each counted once. */
  donors: number;
  /** Of those, giving blood for the first time ever. */
  firstTime: number;
  /** Of those, people who had given blood before the range. */
  returning: number;
  /** People whose last donation was more than 12 months ago (as of today): worth asking back. */
  lapsed: number;
  /** Donors in the range by age today; those with no date of birth are left out. */
  byAge: Record<(typeof AGE_GROUPS)[number], number>;
  /** Donors in the range by race, most first; blank is "Not given". */
  byRace: [string, number][];
}

/** Donor figures for a range, from the accounts and the donation records alone. */
export function donorStats(people: DonorFacts[], records: DonationRecord[], from: string, to: string, now: Date = new Date()): DonorStats {
  const byPerson = new Map<string, string[]>();
  for (const r of counted(records)) {
    if (!r.userId) continue;
    byPerson.set(r.userId, [...(byPerson.get(r.userId) ?? []), dateKey(r.donationDate)]);
  }
  const inRange = (day: string) => day >= from && day <= to;
  const yearAgo = dateKey(new Date(now.getFullYear() - 1, now.getMonth(), now.getDate()));
  let donors = 0, firstTime = 0, returning = 0, lapsed = 0;
  const giverIds = new Set<string>();
  for (const [id, days] of byPerson) {
    const sorted = [...days].sort();
    if (sorted[sorted.length - 1] < yearAgo) lapsed++;
    if (!sorted.some(inRange)) continue;
    donors++;
    giverIds.add(id);
    if (sorted[0] >= from) firstTime++;
    else returning++;
  }
  const byAge = Object.fromEntries(AGE_GROUPS.map((g) => [g, 0])) as DonorStats["byAge"];
  const races = new Map<string, number>();
  for (const p of people) {
    if (!giverIds.has(p.id)) continue;
    const group = ageGroup(calculateAge(p.dateOfBirth, now));
    if (group) byAge[group]++;
    const race = p.race.trim() || "Not given";
    races.set(race, (races.get(race) ?? 0) + 1);
  }
  return {
    newDonors: people.filter((p) => p.createdAt && inRange(dateKey(p.createdAt))).length,
    donors,
    firstTime,
    returning,
    lapsed,
    byAge,
    byRace: [...races].sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0])),
  };
}

/**
 * How many donors who were seen (gave blood or were turned away) were deferred,
 * overall and per reason, most common first. Percentages are whole numbers.
 */
export function deferralRates(deferrals: DeferralRecord[], donationsCounted: number): {
  deferred: number;
  seen: number;
  rate: number;
  reasons: { reason: string; count: number; rate: number }[];
} {
  const active = deferrals.filter((d) => d.status === "active");
  const seen = donationsCounted + active.length;
  const pct = (n: number) => (seen > 0 ? Math.round((n / seen) * 100) : 0);
  const counts = new Map<string, number>();
  for (const d of active) counts.set(d.reason, (counts.get(d.reason) ?? 0) + 1);
  return {
    deferred: active.length,
    seen,
    rate: pct(active.length),
    reasons: [...counts]
      .sort((a, b) => b[1] - a[1] || a[0].localeCompare(b[0]))
      .map(([reason, count]) => ({ reason, count, rate: pct(count) })),
  };
}

/**
 * When an appeal reached its target: the day of the donation that made up the
 * last unit asked for (or the latest donation, when fewer are on file).
 */
export function filledAt(appeal: AppealRecord, records: DonationRecord[]): string | null {
  const mine = counted(records).filter((r) => r.appealId === appeal.id).sort((a, b) => a.donationDate.localeCompare(b.donationDate));
  if (mine.length === 0) return null;
  return mine[Math.min(mine.length, Math.max(1, appeal.unitsNeeded)) - 1].donationDate;
}

export interface AppealEfficiency {
  fulfilled: number;
  /** Appeals no longer running: fulfilled, expired or closed. */
  ended: number;
  rate: number;
  /** Average days from creating the appeal to its last unit, per urgency (null when none was filled). */
  averageDays: { urgency: AppealUrgency; label: string; days: number | null; filled: number }[];
}

/** How well the appeals in a range worked. */
export function appealEfficiency(appeals: AppealRecord[], records: DonationRecord[], now: Date = new Date()): AppealEfficiency {
  const statuses = appeals.map((a) => displayStatus(a, now));
  const fulfilled = statuses.filter((s) => s === "fulfilled").length;
  const ended = statuses.filter((s) => s !== "active").length;
  const averageDays = (["critical", "high", "normal"] as AppealUrgency[]).map((urgency) => {
    const spans = appeals
      .filter((a, i) => a.urgency === urgency && statuses[i] === "fulfilled")
      .map((a) => {
        const at = filledAt(a, records);
        return at ? (new Date(at).getTime() - new Date(a.createdAt).getTime()) / DAY_MS : null;
      })
      .filter((d): d is number => d !== null && d >= 0);
    const days = spans.length ? Math.round((spans.reduce((s, d) => s + d, 0) / spans.length) * 10) / 10 : null;
    return { urgency, label: URGENCY_LABELS[urgency], days, filled: spans.length };
  });
  return { fulfilled, ended, rate: ended > 0 ? Math.round((fulfilled / ended) * 100) : 0, averageDays };
}
