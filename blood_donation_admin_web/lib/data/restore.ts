import { doc, getDoc } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { ROLE_LABELS, type AdminRole } from "@/lib/models/admin";
import type { AuditEntry } from "./audit-log";
import { changeLines } from "./activity";
import { adminFromDoc, setAdminEmailDomain, updateAdmin } from "./admins";
import { appealFromDoc } from "./appeals";
import { planEditNotices, updateAppeal, type AppealEditInput } from "./appeal-changes";
import { eventFromDoc, eventInputFromLog, updateEvent } from "./events";
import { setOwner } from "./owners";

/**
 * One-click restore from the activity log: a super admin puts back the values
 * an entry recorded as "before". The restore is itself a logged change, made
 * through the same save as an ordinary edit (so donors are told of a moved
 * event or appeal as usual). Only changes to plain details can be restored;
 * lab blood types, cancellations and switching accounts off have their own
 * undo on their pages.
 */

const ROLES = Object.keys(ROLE_LABELS) as AdminRole[];
/** A role as logged: its key, or its label in entries made before keys were kept. */
function roleOf(v: unknown): AdminRole | null {
  if (typeof v !== "string") return null;
  if ((ROLES as string[]).includes(v)) return v as AdminRole;
  return ROLES.find((r) => ROLE_LABELS[r] === v) ?? null;
}

function appealInputFromLog(v: Record<string, unknown> | null): AppealEditInput | null {
  if (!v) return null;
  const loc = v.location as { lat?: unknown; lng?: unknown } | undefined;
  if (typeof v.hospital !== "string" || typeof v.expiredAt !== "string" || typeof v.unitsNeeded !== "number"
    || typeof v.urgency !== "string" || typeof v.appealType !== "string"
    || !loc || typeof loc.lat !== "number" || typeof loc.lng !== "number") return null;
  const str = (k: string) => (typeof v[k] === "string" ? (v[k] as string) : "");
  return {
    appealType: v.appealType as AppealEditInput["appealType"], urgency: v.urgency as AppealEditInput["urgency"],
    unitsNeeded: v.unitsNeeded, expiredAt: v.expiredAt, hospital: v.hospital, hospitalAddress: str("hospitalAddress"),
    ...(str("state") ? { state: str("state"), city: str("city"), postcode: str("postcode") } : {}),
    location: { lat: loc.lat, lng: loc.lng }, description: str("description"),
    // Entries from before these fields existed leave them as they are.
    ...Object.fromEntries((["bankPhone", "hoursEn", "hoursMs"] as const).filter((k) => typeof v[k] === "string").map((k) => [k, v[k] as string])),
  };
}

/** Whether this entry can be restored with one click. */
export function canRestore(e: Pick<AuditEntry, "action" | "before">): boolean {
  const b = e.before;
  switch (e.action) {
    case "event.edit":
    case "event.restore":
      return eventInputFromLog(b) !== null;
    case "appeal.edit":
    case "appeal.restore":
      return appealInputFromLog(b) !== null;
    case "admin.edit":
    case "admin.role_change":
    case "admin.restore":
      return !!b && (typeof b.fullName === "string" || roleOf(b.role) !== null);
    case "event.reassign":
    case "appeal.reassign":
      return typeof b?._ownerId === "string";
    case "settings.email_domain":
    case "settings.restore":
      return typeof b?.adminEmailDomain === "string";
    default:
      return false;
  }
}

/** What restoring puts back, as "field: now → restored" lines. */
export function restoreLines(e: Pick<AuditEntry, "before" | "after">): string[] {
  return changeLines({ before: e.after, after: e.before }, 12);
}

/**
 * Later entries about the same thing, newest first: a restore puts back the
 * values from before this change and would overwrite what they changed.
 * Viewing an IC or exporting changes nothing, so those do not count.
 */
export function laterChanges(e: AuditEntry, all: AuditEntry[]): AuditEntry[] {
  if (!e.at) return [];
  return all
    .filter((o) => o.id !== e.id && o.targetType === e.targetType && o.targetId === e.targetId
      && o.at !== null && o.at > e.at! && o.action !== "donor.view_id" && o.action !== "data.export")
    .sort((a, b) => b.at!.localeCompare(a.at!));
}

/** Puts back the entry's "before" values on the thing as it is now. */
export async function restoreEntry(e: AuditEntry, adminId: string, names: Map<string, string>): Promise<void> {
  if (!canRestore(e)) throw new Error("This change cannot be restored from the log.");
  const before = e.before!;
  const load = async (path: string, id: string) => {
    const snap = await getDoc(doc(firestore, path, id));
    if (!snap.exists()) throw new Error("It no longer exists.");
    return snap;
  };
  switch (e.action) {
    case "event.edit":
    case "event.restore": {
      const snap = await load("events", e.targetId);
      const current = eventFromDoc(snap.id, snap.data());
      if (current.voided) throw new Error("This event was voided; bring it back first.");
      if (current.status === "cancelled") throw new Error("This event is cancelled; its details cannot be restored.");
      await updateEvent(current, eventInputFromLog(before)!, e.id);
      return;
    }
    case "appeal.edit":
    case "appeal.restore": {
      const snap = await load("emergencyAppeals", e.targetId);
      const current = appealFromDoc(snap.id, snap.data());
      const input = appealInputFromLog(before)!;
      await updateAppeal(current, input, await planEditNotices(current, input), adminId, e.id);
      return;
    }
    case "admin.edit":
    case "admin.role_change":
    case "admin.restore": {
      const snap = await load("admins", e.targetId);
      const current = adminFromDoc(snap.id, snap.data());
      await updateAdmin(current, {
        fullName: typeof before.fullName === "string" ? before.fullName : current.fullName,
        role: roleOf(before.role) ?? current.role,
      }, e.id);
      return;
    }
    case "event.reassign":
    case "appeal.reassign": {
      const kind = e.action === "event.reassign" ? "event" : "appeal";
      const snap = await load(kind === "event" ? "events" : "emergencyAppeals", e.targetId);
      const data = snap.data();
      const ownerId = String(data.ownerId || data.createdBy || "");
      await setOwner({ kind, id: e.targetId, label: e.targetLabel, ownerId }, before._ownerId as string, names, e.id);
      return;
    }
    case "settings.email_domain":
    case "settings.restore": {
      const snap = await getDoc(doc(firestore, "settings", "console"));
      const current = snap.exists() ? String(snap.data().adminEmailDomain ?? "") : "";
      await setAdminEmailDomain(before.adminEmailDomain as string, adminId, current, e.id);
      return;
    }
  }
}
