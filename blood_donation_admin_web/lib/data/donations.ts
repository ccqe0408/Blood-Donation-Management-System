import { Timestamp, collection, doc, runTransaction, serverTimestamp, type DocumentData } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { recordActivity } from "./audit-log";
import { toIso } from "./convert";
import { loadEntries, prepareLimit } from "./donor-limits";
import { notifyUsers } from "./notifications";
import { sequenceNumbers } from "@/lib/utils/text";
import { dateKey } from "@/lib/dashboard/date-ranges";

export type DonationType = "whole_blood" | "component";
export type DonationStatus = "active" | "cancelled";

/** "active" is stored; staff see it as Recorded: it counts in totals, recovery and reports. */
export const DONATION_STATUS_LABELS: Record<DonationStatus, string> = { active: "Recorded", cancelled: "Cancelled" };

export interface DonationRecord {
  id: string;
  userId: string;
  donorName: string;
  bloodNo: string;
  bloodType: string;
  volumeMl: number;
  donationDate: string;
  donationType: DonationType;
  eventId: string;
  eventName: string;
  location: string;
  recordedBy: string;
  notes: string | null;
  /** A cancelled record was a mistake, not a donation: it never counts. */
  status: DonationStatus;
  nextEligibleDate: string | null;
  /** Set when the donation counts towards an appeal; such a donation has no event. */
  appealId: string | null;
  /** What the eligibility check warned about when it was recorded, if anything. */
  eligibilityIssue: string | null;
  /** Why staff recorded the donation despite that warning. */
  overrideReason: string | null;
  cancelReason: string | null;
  /** When it was entered; older records without one count from the donation date. */
  createdAt?: string;
  /** When it was last edited or cancelled, if ever. */
  changedAt?: string | null;
  /** The number on the blood bag, scanned in the admin app; older records have none. */
  bagNo?: string | null;
  /** Measured on site before the donation; older records have none. */
  weightKg?: number | null;
  haemoglobin?: number | null;
  bloodPressure?: string | null;
}

export type DonorLookup = Map<string, { fullName: string; bloodNo: string }>;

/** When a stored record was last edited or cancelled, if ever. */
export function recordChangedAt(data: DocumentData): string | null {
  return [toIso(data.updatedAt), toIso(data.cancelledAt)].filter((t): t is string => !!t).sort().at(-1) ?? null;
}

export function donationFromDoc(id: string, data: DocumentData, donors: DonorLookup): DonationRecord {
  const donor = donors.get(data.userId);
  return {
    id,
    userId: data.userId ?? "",
    donorName: donor?.fullName || "Unknown donor",
    bloodNo: donor?.bloodNo || "—",
    bloodType: data.bloodType ?? "",
    volumeMl: typeof data.volumeMl === "number" ? data.volumeMl : 0,
    donationDate: toIso(data.donationDate) ?? new Date(0).toISOString(),
    donationType: data.donationType === "component" ? "component" : "whole_blood",
    eventId: data.eventId ?? "",
    eventName: data.eventName ?? "",
    location: data.location ?? "",
    recordedBy: data.recordedBy ?? "",
    notes: data.notes ?? null,
    status: data.status === "cancelled" ? "cancelled" : "active",
    nextEligibleDate: toIso(data.nextEligibleDate),
    appealId: typeof data.appealId === "string" && data.appealId ? data.appealId : null,
    eligibilityIssue: data.eligibilityIssue || null,
    overrideReason: data.overrideReason || null,
    cancelReason: data.cancelReason || null,
    createdAt: toIso(data.createdAt) ?? undefined,
    changedAt: recordChangedAt(data),
    bagNo: data.bagNo || null,
    weightKg: typeof data.weightKg === "number" ? data.weightKg : null,
    haemoglobin: typeof data.haemoglobin === "number" ? data.haemoglobin : null,
    bloodPressure: typeof data.bpSystolic === "number" && typeof data.bpDiastolic === "number" ? `${data.bpSystolic}/${data.bpDiastolic}` : null,
  };
}

/** DON-2026-0123 for each record, by the order they were entered in each year. */
export function donationNumbers(records: Pick<DonationRecord, "id" | "createdAt" | "donationDate">[]): Map<string, string> {
  return sequenceNumbers(records.map((r) => ({ id: r.id, createdAt: r.createdAt ?? r.donationDate })), "DON");
}

/**
 * Whether a record came from one of the chosen sources: "events" or "appeals"
 * for all of them, "type:emergency" / "type:low_inventory" for an appeal type,
 * "e:<id>" or "a:<id>" for one event or appeal. Nothing chosen means any source.
 */
export function matchesSource(
  record: Pick<DonationRecord, "eventId" | "appealId">,
  sources: string[],
  appealTypeOf: (appealId: string) => string | undefined,
): boolean {
  if (sources.length === 0) return true;
  return sources.some((s) => {
    if (s === "events") return !record.appealId;
    if (s === "appeals") return !!record.appealId;
    if (s.startsWith("type:")) return !!record.appealId && appealTypeOf(record.appealId) === s.slice(5);
    if (s.startsWith("e:")) return !record.appealId && record.eventId === s.slice(2);
    if (s.startsWith("a:")) return record.appealId === s.slice(2);
    return false;
  });
}

/** The fields staff can correct, as a change history entry names them. */
export type EditableField = "bloodType" | "volumeMl" | "donationType" | "notes";
export type DonationChanges = Pick<DonationRecord, EditableField>;
export type FieldChange = { from: string | number | null; to: string | number | null };

/**
 * One entry in a record's history (donationRecords/{id}/history), written by
 * both the admin app (RecordChange) and this console: who recorded, edited or
 * cancelled it, when, why, and for an edit what changed. Entries are only
 * ever added.
 */
export interface RecordChange {
  id: string;
  action: "created" | "edited" | "cancelled";
  by: string;
  at: string | null;
  reason: string | null;
  /** The bag number and the event can only be corrected in the admin app. */
  changes: Partial<Record<EditableField | "bagNo" | "eventName", FieldChange>>;
}

export function recordChangeFromDoc(id: string, data: DocumentData): RecordChange {
  return {
    id,
    action: data.action === "edited" || data.action === "cancelled" ? data.action : "created",
    by: data.by ?? "",
    // Null for a moment while a new entry waits for the server's time.
    at: toIso(data.at),
    reason: data.reason || null,
    changes: data.changes && typeof data.changes === "object" ? data.changes : {},
  };
}

const notesValue = (notes: string | null) => (notes ?? "").trim() || null;

/** The editable fields that differ; empty and missing notes count as the same. */
export function diffDonation(before: DonationChanges, after: DonationChanges): Partial<Record<EditableField, FieldChange>> {
  const pairs: [EditableField, FieldChange["from"], FieldChange["to"]][] = [
    ["bloodType", before.bloodType, after.bloodType],
    ["volumeMl", before.volumeMl, after.volumeMl],
    ["donationType", before.donationType, after.donationType],
    ["notes", notesValue(before.notes), notesValue(after.notes)],
  ];
  return Object.fromEntries(pairs.filter(([, from, to]) => from !== to).map(([field, from, to]) => [field, { from, to }]));
}

const FIELD_LABELS: Record<EditableField | "bagNo" | "eventName", string> = {
  bloodType: "Blood type", volumeMl: "Volume", donationType: "Donation type", notes: "Notes", bagNo: "Bag No",
  eventName: "Event",
};

function showValue(field: string, value: FieldChange["from"]): string {
  if (value === null || value === undefined) return "(none)";
  if (field === "volumeMl") return `${value} ml`;
  if (field === "donationType") return value === "component" ? "Component" : "Whole blood";
  return String(value);
}

/** Fields the donor sees in the app; notes are for staff only. */
export const DONOR_VISIBLE_FIELDS: EditableField[] = ["bloodType", "volumeMl", "donationType"];

const FIELD_LABELS_MS: Record<EditableField, string> = {
  bloodType: "Jenis darah", volumeMl: "Isipadu", donationType: "Jenis derma", notes: "Nota",
};

function showValueMs(field: string, value: FieldChange["from"]): string {
  if (field === "donationType") return value === "component" ? "Komponen" : "Darah penuh";
  return showValue(field, value);
}

const DAY = new Intl.DateTimeFormat("en-MY", { day: "numeric", month: "short", year: "numeric" });

/**
 * What the donor is told about a correction: what changed and why, in English
 * and Malay. Null when only staff notes changed, which the donor never sees.
 */
export function donationUpdateMessage(
  record: Pick<DonationRecord, "eventName" | "donationDate">,
  changes: RecordChange["changes"],
  reason: string,
): { title: string; body: string; titleMs: string; bodyMs: string } | null {
  const shown = DONOR_VISIBLE_FIELDS.filter((f) => changes[f]);
  if (shown.length === 0) return null;
  const en = shown.map((f) => `${FIELD_LABELS[f]} ${showValue(f, changes[f]!.from)} → ${showValue(f, changes[f]!.to)}`).join("; ");
  const ms = shown.map((f) => `${FIELD_LABELS_MS[f]} ${showValueMs(f, changes[f]!.from)} → ${showValueMs(f, changes[f]!.to)}`).join("; ");
  const day = DAY.format(new Date(record.donationDate));
  return {
    title: "Donation Record Updated",
    body: `Your donation on ${day} at ${record.eventName} was corrected: ${en}. Reason: ${reason}`,
    titleMs: "Rekod Derma Dikemaskini",
    bodyMs: `Derma anda pada ${day} di ${record.eventName} telah dibetulkan: ${ms}. Sebab: ${reason}`,
  };
}

/** What the donor is told when a record is cancelled, with the reason. */
export function donationCancelMessage(
  record: { eventName: string; donationDate: string },
  reason: string,
): { title: string; body: string; titleMs: string; bodyMs: string } {
  const day = DAY.format(new Date(record.donationDate));
  return {
    title: "Donation Record Cancelled",
    body: `Your donation record for ${day} at ${record.eventName} was cancelled and no longer counts as a donation. Reason: ${reason}`,
    titleMs: "Rekod Derma Dibatalkan",
    bodyMs: `Rekod derma anda pada ${day} di ${record.eventName} telah dibatalkan dan tidak lagi dikira sebagai derma. Sebab: ${reason}`,
  };
}

/** "Blood type A+ → B+; Volume 350 ml → 450 ml", as the admin app words it. */
export function changeSummary(changes: RecordChange["changes"]): string {
  return Object.entries(changes)
    .map(([field, c]) => `${FIELD_LABELS[field as EditableField] ?? field} ${showValue(field, c!.from)} → ${showValue(field, c!.to)}`)
    .join("; ");
}

/**
 * Why a corrected blood type cannot be saved, or null when it can: a donation
 * counted towards an appeal must stay a type the appeal can use, as the admin
 * app requires when recording it.
 */
export function appealBloodTypeError(
  record: Pick<DonationRecord, "appealId">,
  bloodType: string,
  appeal: { bloodType: string; compatibleBloodTypes: string[] } | null,
): string | null {
  if (!record.appealId || !appeal) return null;
  if (appeal.compatibleBloodTypes.includes(bloodType)) return null;
  return `This donation counts towards a ${appeal.bloodType} appeal, which can only use ${appeal.compatibleBloodTypes.join(", ")}.`;
}

/** The admin who entered it or a super admin, as the security rules also check. */
export function canEditDonation(record: DonationRecord, adminId: string, isSuperAdmin: boolean): boolean {
  return record.status !== "cancelled" && (isSuperAdmin || record.recordedBy === adminId);
}

/** Same intervals as the mobile apps: 14 days after a component donation, 90 after whole blood. */
export function calculateNextEligible(donationDate: Date, donationType: DonationType): Date {
  const days = donationType === "component" ? 14 : 90;
  return new Date(donationDate.getTime() + days * 24 * 60 * 60 * 1000);
}

/** A new entry in the record's history; only `by` == the signed-in admin may add one. */
function historyRef(recordId: string) {
  return doc(collection(firestore, "donationRecords", recordId, "history"));
}

/**
 * Saves staff's corrections with why they were made, and adds what changed
 * to the record's history in the same transaction, as the admin app does. A
 * cancelled record stays as it was cancelled, and a donation that counted
 * towards an appeal can only take a blood type the appeal can use.
 */
export async function updateDonation(
  record: DonationRecord,
  changes: DonationChanges,
  who: { reason: string; adminId: string },
): Promise<void> {
  const reason = who.reason.trim();
  if (!reason) throw new Error("Say why the record is being changed.");
  const changed = diffDonation(record, changes);
  if (Object.keys(changed).length === 0) throw new Error("Nothing was changed.");
  const recordRef = doc(firestore, "donationRecords", record.id);
  const entries = await loadEntries(record.userId);
  await runTransaction(firestore, async (tx) => {
    const stored = await tx.get(recordRef);
    if (stored.data()?.status === "cancelled") throw new Error("This record has been cancelled and can no longer be edited.");
    if (record.appealId && changed.bloodType) {
      // Checked against the appeal as stored now, not as the page last saw it.
      const snap = await tx.get(doc(firestore, "emergencyAppeals", record.appealId));
      const data = snap.exists() ? snap.data() : null;
      const problem = appealBloodTypeError(record, changes.bloodType, data && {
        bloodType: data.bloodType ?? "", compatibleBloodTypes: Array.isArray(data.compatibleBloodTypes) ? data.compatibleBloodTypes : [],
      });
      if (problem) throw new Error(problem);
    }
    const nextEligibleDate = Timestamp.fromDate(calculateNextEligible(new Date(record.donationDate), changes.donationType));
    const saveLimit = await prepareLimit(tx, record.userId, entries, who.adminId, {
      change: { kind: "donations", id: record.id, fields: { ...stored.data(), nextEligibleDate } },
    });
    tx.update(recordRef, {
      bloodType: changes.bloodType,
      volumeMl: changes.volumeMl,
      donationType: changes.donationType,
      notes: notesValue(changes.notes),
      nextEligibleDate,
      updatedBy: who.adminId,
      updatedAt: serverTimestamp(),
    });
    tx.set(historyRef(record.id), { action: "edited", by: who.adminId, at: serverTimestamp(), reason, changes: changed });
    saveLimit();
  });
  await recordActivity({
    action: "donation.edit", targetType: "donation", targetId: record.id, targetLabel: `${record.donorName} · ${record.eventName}`,
    before: Object.fromEntries(Object.entries(changed).map(([k, v]) => [k, v!.from])), after: Object.fromEntries(Object.entries(changed).map(([k, v]) => [k, v!.to])), reason,
  });
  // A change to staff notes alone is not something the donor sees, so they are not told.
  const message = donationUpdateMessage(record, changed, reason);
  if (!message) return;
  await notifyUsers([record.userId], {
    ...message,
    type: "donation_updated",
    relatedId: record.id,
    priority: "normal",
    targetBloodTypes: null,
  });
}

/**
 * Cancels a record entered by mistake, as the admin app does: a record that
 * counted towards an appeal gives its unit back in the same transaction, so
 * the appeal's count never drifts if one of the two writes fails. Why, and
 * by whom, goes on the record and into its history.
 */
export async function cancelDonation(record: Pick<DonationRecord, "id" | "userId">, who: { reason: string; adminId: string }): Promise<void> {
  const reason = who.reason.trim();
  if (!reason) throw new Error("Say why the record is being cancelled.");
  const recordRef = doc(firestore, "donationRecords", record.id);
  const entries = await loadEntries(record.userId);
  const data = await runTransaction(firestore, async (tx) => {
    const snap = await tx.get(recordRef);
    const stored = snap.exists() ? snap.data() : null;
    if (!stored || stored.status === "cancelled") return null;
    const appealRef = typeof stored.appealId === "string" && stored.appealId
      ? doc(firestore, "emergencyAppeals", stored.appealId)
      : null;
    const appeal = appealRef ? await tx.get(appealRef) : null;
    const saveLimit = await prepareLimit(tx, record.userId, entries, who.adminId, {
      change: { kind: "donations", id: record.id, fields: { ...stored, status: "cancelled" } },
    });
    tx.update(recordRef, { status: "cancelled", cancelReason: reason, cancelledBy: who.adminId, cancelledAt: serverTimestamp() });
    tx.set(historyRef(record.id), { action: "cancelled", by: who.adminId, at: serverTimestamp(), reason });
    // A donation the lab result already took off the appeal has no unit to give back.
    if (appealRef && appeal?.exists() && stored.countsTowardAppeal !== false) {
      const collected = typeof appeal.data().unitsCollected === "number" ? appeal.data().unitsCollected : 0;
      tx.update(appealRef, { unitsCollected: Math.max(0, collected - 1) });
    }
    saveLimit();
    return stored;
  });
  if (data) {
    await recordActivity({
      action: "donation.cancel", targetType: "donation", targetId: record.id, targetLabel: `${data.donorName ?? ""} · ${data.eventName ?? ""}`.replace(/^ · /, ""),
      before: { status: "active" }, after: { status: "cancelled" }, reason,
    });
  }
  if (!data?.userId) return;
  const donationDate = toIso(data.donationDate) ?? new Date().toISOString();
  await notifyUsers([data.userId], {
    ...donationCancelMessage({ eventName: data.eventName ?? "", donationDate }, reason),
    type: "donation_cancelled",
    relatedId: record.id,
    priority: "normal",
    targetBloodTypes: null,
  });
}

function csvEscape(value: string | number): string {
  const str = String(value);
  return /[",\n]/.test(str) ? `"${str.replace(/"/g, '""')}"` : str;
}

/**
 * CSV of [records]; [adminNames] turns the recording admin's id into a name and
 * [appealLabels] an appeal's id into its label.
 */
export function donationsToCsv(
  records: DonationRecord[],
  adminNames: Map<string, string> = new Map(),
  appealLabels: Map<string, string> = new Map(),
  numbers: Map<string, string> = new Map(),
): string {
  const header = ["Record No.", "Date", "Donor Name", "Blood No.", "Blood Type", "Volume (ml)", "Type", "Event", "Location", "Recorded By", "Status", "Appeal"];
  const rows = records.map((r) => [
    numbers.get(r.id) ?? "",
    dateKey(r.donationDate),
    r.donorName,
    r.bloodNo,
    r.bloodType,
    r.volumeMl,
    r.donationType,
    r.eventName,
    r.location,
    adminNames.get(r.recordedBy) ?? r.recordedBy,
    DONATION_STATUS_LABELS[r.status],
    r.appealId ? appealLabels.get(r.appealId) ?? r.appealId : "",
  ].map(csvEscape).join(","));
  return [header.join(","), ...rows].join("\n");
}
