import { doc, runTransaction, serverTimestamp, type DocumentData } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { auditWrite } from "./audit-log";
import { toIso } from "./convert";
import { loadEntries, prepareLimit } from "./donor-limits";

/**
 * Why a donor was turned away on site, as recorded in the admin app
 * (lib/models/deferral_model.dart) - the same codes and wording.
 */
export const DEFERRAL_REASONS: Record<string, string> = {
  low_haemoglobin: "Low haemoglobin",
  low_weight: "Under 45 kg",
  blood_pressure: "Blood pressure out of range",
  unwell: "Unwell or recent illness",
  medication: "On medication",
  recent_procedure: "Recent tattoo, piercing or surgery",
  recent_travel: "Recent travel abroad",
  other: "Other",
};

export interface DeferralRecord {
  id: string;
  userId: string;
  /** The event it was recorded at. */
  eventId: string;
  reason: string;
  notes: string | null;
  /** ISO date the deferral ends, or null when it is for good. */
  deferredUntil: string | null;
  createdAt: string | null;
  /** The admin who recorded it. */
  recordedBy: string;
  status: "active" | "cancelled";
}

export function deferralFromDoc(id: string, data: DocumentData): DeferralRecord {
  return {
    id,
    userId: data.userId ?? "",
    eventId: data.eventId ?? "",
    reason: DEFERRAL_REASONS[data.reason] ?? String(data.reason ?? "Other"),
    notes: (data.notes as string | null) ?? null,
    deferredUntil: toIso(data.deferredUntil),
    createdAt: toIso(data.createdAt),
    recordedBy: data.recordedBy ?? "",
    status: data.status === "cancelled" ? "cancelled" : "active",
  };
}

/** Whether the deferral still keeps the donor out on [now]; the day it ends is free. */
export function deferralApplies(d: Pick<DeferralRecord, "status" | "deferredUntil">, now: Date = new Date()): boolean {
  if (d.status !== "active") return false;
  if (d.deferredUntil === null) return true;
  const until = new Date(d.deferredUntil);
  return now < new Date(until.getFullYear(), until.getMonth(), until.getDate());
}

/** Why someone else's deferral has no Cancel button (same words as the admin app). */
export const CANCEL_DEFERRAL_HINT = "Only whoever recorded this deferral, or a super admin, can cancel it.";

/** Whoever recorded it or a super admin, as the security rules also check. */
export function canCancelDeferral(d: Pick<DeferralRecord, "recordedBy">, me: { id: string; role: string }): boolean {
  return me.role === "super_admin" || d.recordedBy === me.id;
}

/**
 * Cancels a deferral entered by mistake, as the admin app does: it stays on
 * file, marked cancelled with who did it, and the donor may give blood again
 * unless something else, under this account or an earlier one, keeps them out.
 */
export async function cancelDeferral(deferral: Pick<DeferralRecord, "id" | "userId">, adminId: string, label = ""): Promise<void> {
  const ref = doc(firestore, "deferrals", deferral.id);
  const entries = await loadEntries(deferral.userId);
  await runTransaction(firestore, async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists() || snap.data().status === "cancelled") return;
    const saveLimit = await prepareLimit(tx, deferral.userId, entries, adminId, {
      change: { kind: "deferrals", id: deferral.id, fields: { ...snap.data(), status: "cancelled" } },
    });
    tx.update(ref, { status: "cancelled", cancelledBy: adminId, cancelledAt: serverTimestamp() });
    tx.set(...auditWrite({
      actorId: adminId, action: "deferral.cancel", targetType: "deferral", targetId: deferral.id, targetLabel: label,
      before: { status: "active" }, after: { status: "cancelled" },
    }));
    saveLimit();
  });
}
