import type { DocumentData } from "firebase/firestore";
import { toIso } from "./convert";
import type { DonationRecord } from "./donations";
import { identityId } from "./donor-limits";
import { myKadBirthDate } from "@/lib/utils/donor-identity";

export interface DonorRecord {
  id: string;
  fullName: string;
  icPassport: string;
  /** Where limits are held against this IC or passport (donorLimits). */
  identityId: string | null;
  bloodNo: string;
  bloodType: string;
  dateOfBirth: string | null;
  /** Asked for since the PDN rules; null on older accounts. */
  weightKg: number | null;
  /** Whether a blood bank lab confirmed the blood type, rather than the donor reporting it. */
  bloodTypeConfirmed: boolean;
  bloodTypeConfirmedAt: string | null;
  bloodTypeConfirmedBy: string | null;
  /** What the donor entered before the lab's result replaced it, so a confirmation made in error can be undone. */
  selfReportedBloodType: string | null;
  /** Deactivated by the blood bank (duplicate account, donor's request, can never donate): no more notices. */
  accountStatus: "active" | "deactivated";
  deactivatedAt: string | null;
  deactivatedBy: string | null;
  deactivationReason: string | null;
  createdAt: string | null;
  /** The privacy notice version the donor agreed to (PDPA), and when. */
  privacyConsentVersion: string | null;
  privacyConsentAt: string | null;
  mobile: string;
  race: string;
  city: string;
  state: string;
}

export function donorFromDoc(id: string, data: DocumentData): DonorRecord {
  return {
    id,
    fullName: data.fullName ?? "",
    icPassport: data.icPassport ?? "",
    identityId: identityId(data),
    bloodNo: data.bloodNo ?? "",
    bloodType: data.bloodType ?? "",
    dateOfBirth: toIso(data.dateOfBirth) ?? myKadBirthDate(data.icPassport ?? ""),
    weightKg: typeof data.weightKg === "number" ? data.weightKg : null,
    bloodTypeConfirmed: data.bloodTypeConfirmed === true,
    bloodTypeConfirmedAt: toIso(data.bloodTypeConfirmedAt),
    bloodTypeConfirmedBy: data.bloodTypeConfirmedBy || null,
    selfReportedBloodType: data.selfReportedBloodType || null,
    accountStatus: data.accountStatus === "deactivated" ? "deactivated" : "active",
    deactivatedAt: toIso(data.deactivatedAt),
    deactivatedBy: data.deactivatedBy || null,
    deactivationReason: data.deactivationReason || null,
    createdAt: toIso(data.createdAt),
    privacyConsentVersion: data.privacyConsentVersion || null,
    privacyConsentAt: toIso(data.privacyConsentAt),
    mobile: data.mobile ?? "",
    race: data.race ?? "",
    city: data.city ?? "",
    state: data.state ?? "",
  };
}

/**
 * The privacy notice donors are asked to agree to now - the same as the donor
 * app's PrivacyNotice.version (blood_donation_user/lib/models/privacy_notice.dart).
 * Change both together.
 */
export const CURRENT_PRIVACY_NOTICE = "2026-12-21";

/** Full years since [dob], or null when the donor never gave a date of birth. */
export function calculateAge(dob: string | null, now: Date = new Date()): number | null {
  if (!dob) return null;
  const birth = new Date(dob);
  let age = now.getFullYear() - birth.getFullYear();
  const monthDiff = now.getMonth() - birth.getMonth();
  if (monthDiff < 0 || (monthDiff === 0 && now.getDate() < birth.getDate())) age--;
  return age;
}

/** Totals over the donations that count - a cancelled record was a mistake, not a donation. */
export function donationSummary(history: DonationRecord[]): { totalVolumeMl: number; lastDonation: DonationRecord | null } {
  const counted = history
    .filter((d) => d.status !== "cancelled")
    .sort((a, b) => b.donationDate.localeCompare(a.donationDate));
  return {
    totalVolumeMl: counted.reduce((sum, d) => sum + d.volumeMl, 0),
    lastDonation: counted[0] ?? null,
  };
}
