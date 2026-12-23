import type { DocumentData } from "firebase/firestore";
import { calculateNextEligible, type DonationRecord } from "./donations";
import { formatDate } from "@/lib/utils/format";
import { deferralApplies, deferralFromDoc, type DeferralRecord } from "./deferrals";
import { limitBlocks, type DonorLimit } from "./donor-limits";

/** Pusat Darah Negara's rules, as in both apps' DonorEligibility. */
export const MIN_DONOR_AGE = 17;
export const MAX_DONOR_AGE = 70;
/** The oldest a donor may give blood for the first time. */
export const FIRST_TIME_MAX_AGE = 60;
export const MIN_WEIGHT_KG = 45;
/** The longest recovery period (whole blood), so older records never matter. */
export const RECOVERY_LOOKBACK_DAYS = 90;

function asDate(value: unknown): Date | null {
  if (value instanceof Date) return value;
  if (value && typeof (value as { toDate?: unknown }).toDate === "function") return (value as { toDate(): Date }).toDate();
  return null;
}

/**
 * Donors whose counted donations in [records] (raw donationRecords data) still
 * have them in their recovery period at [now]. Cancelled records are mistakes,
 * not donations, and are ignored.
 */
export function recoveringDonorIds(records: DocumentData[], now: Date): Set<string> {
  const ids = new Set<string>();
  for (const r of records) {
    if (r.status === "cancelled" || !r.userId) continue;
    const donated = asDate(r.donationDate);
    if (!donated) continue;
    const next = asDate(r.nextEligibleDate) ?? calculateNextEligible(donated, r.donationType === "component" ? "component" : "whole_blood");
    if (now < next) ids.add(r.userId);
  }
  return ids;
}

/**
 * Donors that an active deferral in [deferrals] (raw deferrals data, recorded
 * on site in the admin app) still keeps from donating at [now].
 */
export function deferredDonorIds(deferrals: DocumentData[], now: Date): Set<string> {
  const ids = new Set<string>();
  for (const d of deferrals) {
    if (d.userId && deferralApplies(deferralFromDoc("", d), now)) ids.add(d.userId);
  }
  return ids;
}

/**
 * Whether a donor's age and weight allow them to give blood, so an appeal
 * alert may reach them. Over [FIRST_TIME_MAX_AGE] only a donor who has given
 * before qualifies; [hasDonatedBefore] answers that for them. An unknown date
 * of birth or weight does not block accounts made before they were asked for.
 */
export function canBeAlerted(user: DocumentData, now: Date, hasDonatedBefore = true): boolean {
  if (user.accountStatus === "deactivated") return false;
  if (typeof user.weightKg === "number" && user.weightKg < MIN_WEIGHT_KG) return false;
  const dob = asDate(user.dateOfBirth);
  if (!dob) return true;
  const age = ageOn(dob, now);
  if (age > FIRST_TIME_MAX_AGE && !hasDonatedBefore) return false;
  return age >= MIN_DONOR_AGE && age <= MAX_DONOR_AGE;
}

/** Whether only a donor's history can tell if they may give: past the first-time age limit. */
export function needsDonationHistory(user: DocumentData, now: Date): boolean {
  const dob = asDate(user.dateOfBirth);
  return dob !== null && ageOn(dob, now) > FIRST_TIME_MAX_AGE;
}

function ageOn(dateOfBirth: Date, day: Date): number {
  let age = day.getFullYear() - dateOfBirth.getFullYear();
  if (day.getMonth() < dateOfBirth.getMonth() || (day.getMonth() === dateOfBirth.getMonth() && day.getDate() < dateOfBirth.getDate())) age--;
  return age;
}

const shortDate = (d: Date) => formatDate(d);
const startOfDay = (d: Date) => new Date(d.getFullYear(), d.getMonth(), d.getDate());

/**
 * Why the donor cannot give blood on [now], or null when they can - the same
 * checks, in the same order, as the admin app's DonorEligibility.reasonNotEligible:
 * a blood type, aged 17 to 70 (first-time donors only up to 60), at least
 * 45 kg, no deferral in force, past the recovery period of the latest counted
 * donation, and nothing else held against their IC or passport (from an
 * account they deleted). A missing date of birth or weight is not held against accounts
 * made before they were asked for.
 */
export function reasonNotEligible(args: {
  bloodType: string;
  dateOfBirth: string | null;
  weightKg?: number | null;
  records: Pick<DonationRecord, "status" | "donationDate" | "donationType" | "nextEligibleDate">[];
  deferrals: Pick<DeferralRecord, "status" | "deferredUntil" | "reason">[];
  limit?: DonorLimit | null;
  now?: Date;
}): string | null {
  const now = args.now ?? new Date();
  if (!args.bloodType) return "No blood type on the profile yet.";
  if (args.dateOfBirth) {
    const age = ageOn(new Date(args.dateOfBirth), now);
    if (age < MIN_DONOR_AGE) return `Under ${MIN_DONOR_AGE} (aged ${age}).`;
    if (age > MAX_DONOR_AGE) return `Over ${MAX_DONOR_AGE} (aged ${age}).`;
    if (age > FIRST_TIME_MAX_AGE && !args.records.some((r) => r.status !== "cancelled")) {
      return `Aged ${age} with no earlier donation on record; first-time donors must be ${FIRST_TIME_MAX_AGE} or younger.`;
    }
  }
  if (args.weightKg != null && args.weightKg < MIN_WEIGHT_KG) {
    return `Weighs ${args.weightKg} kg; donors must weigh at least ${MIN_WEIGHT_KG} kg.`;
  }
  // The deferral keeping them out longest; one for good outlasts any date.
  const blocking = args.deferrals
    .filter((d) => deferralApplies(d, now))
    .sort((a, b) => (a.deferredUntil === null ? -1 : b.deferredUntil === null ? 1 : b.deferredUntil.localeCompare(a.deferredUntil)))[0];
  if (blocking) {
    return blocking.deferredUntil === null
      ? `Deferred for good: ${blocking.reason}.`
      : `Deferred until ${shortDate(new Date(blocking.deferredUntil))}: ${blocking.reason}.`;
  }
  const latest = args.records
    .filter((r) => r.status !== "cancelled")
    .sort((a, b) => b.donationDate.localeCompare(a.donationDate))[0];
  if (latest) {
    const next = latest.nextEligibleDate
      ? new Date(latest.nextEligibleDate)
      : calculateNextEligible(new Date(latest.donationDate), latest.donationType);
    const from = startOfDay(next);
    if (now < from) return `Recovering from the last donation; can donate again from ${shortDate(from)}.`;
  }
  if (args.limit && limitBlocks(args.limit, now)) {
    return args.limit.permanent
      ? "Deferred for good: kept on file for this IC or passport."
      : `Deferred until ${shortDate(new Date(args.limit.earliestDate!))}: kept on file for this IC or passport.`;
  }
  return null;
}

/**
 * What staff must see before the donor gives blood on [now], as the admin
 * app's check-in shows it: written parental consent at 17, and over 60 a
 * yearly medical check-up or a doctor's letter.
 */
export function papersToCheck(dateOfBirth: string | null, now: Date = new Date()): string[] {
  if (!dateOfBirth) return [];
  const age = ageOn(new Date(dateOfBirth), now);
  return [
    ...(age === MIN_DONOR_AGE ? ["Aged 17: check written consent from a parent or guardian."] : []),
    ...(age > FIRST_TIME_MAX_AGE ? ["Over 60: check this year's medical check-up results or a doctor's letter."] : []),
  ];
}

export type EligibilityStatus = "can" | "recovering" | "deferred" | "not_eligible" | "deactivated";

/**
 * A donor's eligibility for lists and summaries: can donate (green), in the
 * recovery period until a date (orange), deferred with the reason (red), or
 * not eligible for another reason such as age (grey). The same checks as
 * reasonNotEligible and the appeal alerts; a deactivated account comes first.
 */
export function donorEligibility(args: Parameters<typeof reasonNotEligible>[0] & { deactivated?: boolean }): {
  status: EligibilityStatus;
  /** Short, for a table cell: "Can donate", "Recovering until 29 Jan 2027", "Deferred". */
  label: string;
  /** The full reason, or null when the donor can give. */
  detail: string | null;
} {
  if (args.deactivated || args.limit?.deactivated) return { status: "deactivated", label: "Account deactivated", detail: "The blood bank deactivated this account." };
  const reason = reasonNotEligible(args);
  if (!reason) return { status: "can", label: "Can donate", detail: null };
  const recovering = reason.match(/can donate again from (.+)\.$/);
  if (recovering) return { status: "recovering", label: `Recovering until ${recovering[1]}`, detail: reason };
  if (reason.startsWith("Deferred")) {
    const why = reason.replace(/^Deferred (for good|until [^:]+): /, "").replace(/\.$/, "");
    return { status: "deferred", label: `Deferred · ${why}`, detail: reason };
  }
  return { status: "not_eligible", label: "Not eligible", detail: reason };
}
