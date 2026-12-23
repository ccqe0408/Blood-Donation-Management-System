import { collection, doc, serverTimestamp, setDoc, writeBatch, type DocumentData, type DocumentReference, type Transaction, type WriteBatch } from "firebase/firestore";
import { firebaseAuth, firestore } from "@/lib/firebase/client";
import { toIso } from "./convert";

/**
 * The activity log (auditLog): one entry per thing an admin did, written in
 * the same batch as the change itself. Entries are only ever added (see
 * firestore.rules) so the log can be trusted.
 */
export type AuditAction =
  | "donor.blood_type_confirm"
  | "donor.blood_type_correct"
  | "donor.blood_type_undo"
  | "donor.deactivate"
  | "donor.reactivate"
  | "donor.view_id"
  | "admin.rename"
  | "admin.password_change"
  | "admin.email_change_request"
  | "admin.email_change"
  | "admin.create"
  | "admin.edit"
  | "admin.role_change"
  | "admin.deactivate"
  | "admin.reactivate"
  | "admin.password_reset_sent"
  | "appeal.create"
  | "appeal.edit"
  | "appeal.raise_urgency"
  | "appeal.resend"
  | "appeal.close"
  | "appeal.reassign"
  | "event.reassign"
  | "event.create"
  | "event.edit"
  | "event.cancel"
  | "event.restore"
  | "event.void"
  | "event.unvoid"
  | "appeal.restore"
  | "admin.restore"
  | "notice.withdraw"
  | "settings.email_domain"
  | "settings.contact"
  | "settings.restore"
  | "donation.edit"
  | "donation.cancel"
  | "deferral.cancel"
  | "report.start"
  | "report.more_time"
  | "report.resolve"
  | "report.reassign"
  | "data.export";

export const AUDIT_ACTION_LABELS: Record<AuditAction, string> = {
  "donor.blood_type_confirm": "Entered lab blood type",
  "donor.blood_type_correct": "Corrected lab blood type",
  "donor.blood_type_undo": "Withdrew lab blood type",
  "donor.deactivate": "Deactivated donor account",
  "donor.reactivate": "Reactivated donor account",
  "donor.view_id": "Viewed full IC / passport",
  "admin.rename": "Changed their name",
  "admin.password_change": "Changed their password",
  "admin.email_change_request": "Asked to change their email",
  "admin.email_change": "Changed their email",
  "admin.create": "Added an admin",
  "admin.edit": "Changed an admin's name",
  "admin.role_change": "Changed an admin's role",
  "admin.deactivate": "Switched an admin account off",
  "admin.reactivate": "Switched an admin account back on",
  "admin.password_reset_sent": "Sent a password reset email",
  "appeal.create": "Created an appeal",
  "appeal.edit": "Edited an appeal",
  "appeal.raise_urgency": "Raised an appeal's urgency",
  "appeal.resend": "Sent an appeal reminder",
  "appeal.close": "Closed an appeal",
  "appeal.reassign": "Handed an appeal to another admin",
  "event.reassign": "Handed an event to another admin",
  "event.create": "Created an event",
  "event.edit": "Edited an event",
  "event.cancel": "Cancelled an event",
  "event.restore": "Restored an event's earlier details",
  "event.void": "Voided an event made by mistake",
  "event.unvoid": "Brought back a voided event",
  "appeal.restore": "Restored an appeal's earlier details",
  "admin.restore": "Restored an admin's earlier name or role",
  "notice.withdraw": "Withdrew a notice and sent a correction",
  "settings.email_domain": "Changed the admin email domain",
  "settings.contact": "Changed the blood bank contact details",
  "settings.restore": "Restored an earlier console setting",
  "donation.edit": "Corrected a donation record",
  "donation.cancel": "Cancelled a donation record",
  "deferral.cancel": "Cancelled a deferral",
  "report.start": "Started on a donor's report",
  "report.more_time": "Gave a donor's report a new reply date",
  "report.resolve": "Answered a donor's report",
  "report.reassign": "Handed a donor's report to another admin",
  "data.export": "Exported data",
};

export interface AuditEntry {
  id: string;
  actorId: string;
  action: string;
  targetType: string;
  targetId: string;
  /** What the target is called, as it read at the time (e.g. the donor's name). */
  targetLabel: string;
  before: Record<string, unknown> | null;
  after: Record<string, unknown> | null;
  reason: string | null;
  at: string | null;
}

export function auditEntryFromDoc(id: string, data: DocumentData): AuditEntry {
  return {
    id,
    actorId: data.actorId ?? "",
    action: data.action ?? "",
    targetType: data.targetType ?? "",
    targetId: data.targetId ?? "",
    targetLabel: data.targetLabel ?? "",
    before: (data.before as Record<string, unknown> | null) ?? null,
    after: (data.after as Record<string, unknown> | null) ?? null,
    reason: (data.reason as string | null) || null,
    at: toIso(data.at),
  };
}

export interface AuditInput {
  actorId: string;
  action: AuditAction;
  targetType: "donor" | "donation" | "appeal" | "event" | "admin" | "deferral" | "export" | "settings";
  targetId: string;
  targetLabel: string;
  before?: Record<string, unknown> | null;
  after?: Record<string, unknown> | null;
  reason?: string | null;
}

/** A new entry's reference and data; `at` is the server's clock, as the rules require. */
export function auditWrite(input: AuditInput): [DocumentReference, DocumentData] {
  return [
    doc(collection(firestore, "auditLog")),
    {
      actorId: input.actorId,
      action: input.action,
      targetType: input.targetType,
      targetId: input.targetId,
      targetLabel: input.targetLabel,
      before: input.before ?? null,
      after: input.after ?? null,
      reason: input.reason?.trim() || null,
      at: serverTimestamp(),
    },
  ];
}

/** An entry to log; in the signed-in admin's name unless actorId says otherwise. */
export type LoggedInput = Omit<AuditInput, "actorId"> & { actorId?: string };

/** The signed-in admin, who every entry is in the name of ("" when no one is, as in tests). */
export function currentActorId(): string {
  return firebaseAuth.currentUser?.uid ?? "";
}

/**
 * Stages a change together with its log entry. The changed document carries
 * logId, the entry's id, and Firestore's rules refuse the change unless that
 * entry is saved in the same write (see loggedChange in firestore.rules).
 */
export function stageLogged(
  w: WriteBatch | Transaction, target: DocumentReference, fields: DocumentData, input: LoggedInput, mode: "update" | "set" = "update",
): void {
  const [ref, data] = auditWrite({ ...input, actorId: input.actorId ?? currentActorId() });
  if (mode === "set") (w as WriteBatch).set(target, { ...fields, logId: ref.id });
  else (w as WriteBatch).update(target, { ...fields, logId: ref.id });
  (w as WriteBatch).set(ref, data);
}

/** Saves one change and its log entry in a single write. */
export async function saveLogged(
  target: DocumentReference, fields: DocumentData, input: LoggedInput, mode: "update" | "set" = "update",
): Promise<void> {
  const batch = writeBatch(firestore);
  stageLogged(batch, target, fields, input, mode);
  await batch.commit();
}

/** Adds an entry to a batch that also carries the change it records. */
export function logInBatch(batch: WriteBatch, input: AuditInput): void {
  const [ref, data] = auditWrite(input);
  batch.set(ref, data);
}

/**
 * Adds an entry for something the signed-in admin just did. Used after a
 * change that saved on its own; a failure here never undoes or blocks the
 * change itself. Does nothing when no one is signed in.
 */
export async function recordActivity(input: Omit<AuditInput, "actorId">): Promise<void> {
  const uid = firebaseAuth.currentUser?.uid;
  if (!uid) return;
  try {
    const [ref, data] = auditWrite({ ...input, actorId: uid });
    await setDoc(ref, data);
  } catch {
    // The change has been saved; the log entry is best effort until rules require it (item 82).
  }
}

/** Groups for the Activity Log's filter. */
export const AUDIT_ACTION_GROUPS: { label: string; prefix: string }[] = [
  { label: "Appeals", prefix: "appeal." },
  { label: "Events", prefix: "event." },
  { label: "Donation records", prefix: "donation." },
  { label: "Donor reports", prefix: "report." },
  { label: "Deferrals", prefix: "deferral." },
  { label: "Donors", prefix: "donor." },
  { label: "Admin accounts", prefix: "admin." },
  { label: "Notices", prefix: "notice." },
  { label: "Exports", prefix: "data." },
  { label: "Console settings", prefix: "settings." },
];
