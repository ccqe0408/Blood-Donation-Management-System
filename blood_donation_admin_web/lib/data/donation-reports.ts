import { Timestamp, collection, doc, query, runTransaction, serverTimestamp, where, type DocumentData } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { stageLogged, type AuditAction } from "./audit-log";
import { toIso } from "./convert";
import { recordChangedAt, type DonationRecord } from "./donations";
import { notifyUsers } from "./notifications";

/**
 * A donor saying something is wrong with one of their donation records
 * (donationReports/{recordId}), sent from the donor app and answered here. The
 * format is shared with both apps: docs/donation-reports-contract.md.
 */
export type ReportStatus = "submitted" | "processing" | "more_time" | "resolved";
export type ReportOutcome = "corrected" | "confirmed";

export const REPORT_STATUS_LABELS: Record<ReportStatus, string> = {
  submitted: "New", processing: "In progress", more_time: "More time needed", resolved: "Resolved",
};
export const REPORT_OUTCOME_LABELS: Record<ReportOutcome, string> = { corrected: "Corrected", confirmed: "Checked, record is right" };

export interface ReportLine {
  kind: ReportStatus;
  text: string;
  at: string | null;
  dueAt: string | null;
  outcome: ReportOutcome | null;
}

export interface DonationReport {
  /** The donation record's id. */
  id: string;
  userId: string;
  message: string;
  status: ReportStatus;
  submittedAt: string | null;
  dueAt: string | null;
  /** Set when handed over; otherwise the event's or appeal's owner answers. */
  assignedTo: string | null;
  log: ReportLine[];
}

const STATUSES = Object.keys(REPORT_STATUS_LABELS) as ReportStatus[];
const statusOf = (v: unknown): ReportStatus => (STATUSES.includes(v as ReportStatus) ? (v as ReportStatus) : "submitted");

export function reportFromDoc(id: string, data: DocumentData): DonationReport {
  return {
    id,
    userId: data.userId ?? "",
    message: data.message ?? "",
    status: statusOf(data.status),
    // Null for a moment while a new report waits for the server's time.
    submittedAt: toIso(data.submittedAt),
    dueAt: toIso(data.dueAt),
    assignedTo: data.assignedTo || null,
    log: (Array.isArray(data.log) ? data.log : []).map((l: DocumentData) => ({
      kind: statusOf(l.kind),
      text: l.text ?? "",
      at: toIso(l.at),
      dueAt: toIso(l.dueAt),
      outcome: l.outcome === "corrected" || l.outcome === "confirmed" ? l.outcome : null,
    })),
  };
}

/** Reports still waiting for an answer. */
export function openReportsQuery() {
  return query(collection(firestore, "donationReports"), where("status", "in", ["submitted", "processing", "more_time"]));
}

export function isOverdue(r: Pick<DonationReport, "status" | "dueAt">, now: Date = new Date()): boolean {
  return r.status !== "resolved" && r.dueAt !== null && new Date(r.dueAt) < now;
}

/** Who should answer: whoever it was handed to, or the owner of the event or appeal. */
export function reportOwner(
  report: Pick<DonationReport, "assignedTo">,
  record: Pick<DonationRecord, "eventId" | "appealId"> | undefined,
  owners: { events: Map<string, string>; appeals: Map<string, string> },
): string {
  if (report.assignedTo) return report.assignedTo;
  if (!record) return "";
  return (record.appealId ? owners.appeals.get(record.appealId) : owners.events.get(record.eventId)) ?? "";
}

/** "Corrected" may only be said once the record was edited or cancelled after the report came in. */
export function correctedSince(record: Pick<DonationRecord, "changedAt">, report: Pick<DonationReport, "submittedAt">): boolean {
  return !!record.changedAt && !!report.submittedAt && record.changedAt > report.submittedAt;
}

/** The end of a chosen day ("2026-12-20") in Malaysia, the last moment of a reply date. */
export function endOfDay(day: string): Date {
  return new Date(`${day}T23:59:59+08:00`);
}

export type ReportStep =
  | { kind: "processing" }
  | { kind: "more_time"; reason: string; day: string }
  | { kind: "resolved"; outcome: ReportOutcome; reply: string };

const ACTIONS: Record<ReportStep["kind"], AuditAction> = {
  processing: "report.start", more_time: "report.more_time", resolved: "report.resolve",
};

const DAY = new Intl.DateTimeFormat("en-MY", { day: "numeric", month: "short", year: "numeric", timeZone: "Asia/Kuala_Lumpur" });

/** What the donor is told, in English and Malay; nothing when someone only starts on it. */
export function reportMessage(
  step: ReportStep, record: Pick<DonationRecord, "eventName" | "donationDate">,
): { title: string; body: string; titleMs: string; bodyMs: string } | null {
  const day = DAY.format(new Date(record.donationDate));
  const about = `your donation on ${day} at ${record.eventName}`;
  const aboutMs = `derma anda pada ${day} di ${record.eventName}`;
  if (step.kind === "more_time") {
    const due = DAY.format(endOfDay(step.day));
    return {
      title: "Your Report Needs More Time",
      body: `We are still checking ${about}. We expect to reply by ${due}. Reason: ${step.reason}`,
      titleMs: "Laporan Anda Memerlukan Lebih Masa",
      bodyMs: `Kami masih menyemak ${aboutMs}. Jawapan dijangka selewat-lewatnya pada ${due}. Sebab: ${step.reason}`,
    };
  }
  if (step.kind === "resolved") {
    const fixed = step.outcome === "corrected";
    return {
      title: "Reply to Your Report",
      body: `We checked ${about}. ${fixed ? "The record has been corrected." : "The record is right as it is."} ${step.reply}`,
      titleMs: "Jawapan kepada Laporan Anda",
      bodyMs: `Kami telah menyemak ${aboutMs}. ${fixed ? "Rekod telah dibetulkan." : "Rekod tersebut adalah betul."} ${step.reply}`,
    };
  }
  return null;
}

/**
 * Takes a report one step on: started, given a new reply date, or answered.
 * Read and saved in one transaction with its activity-log entry, so two admins
 * cannot both answer. The donor is told about a new date and the answer.
 */
export async function advanceReport(
  record: Pick<DonationRecord, "id" | "userId" | "donorName" | "eventName" | "donationDate">,
  input: ReportStep,
  adminId: string,
  now: Date = new Date(),
): Promise<void> {
  const step: ReportStep = input.kind === "more_time" ? { ...input, reason: input.reason.trim() }
    : input.kind === "resolved" ? { ...input, reply: input.reply.trim() } : input;
  if (step.kind === "more_time") {
    if (!step.reason) throw new Error("Say why more time is needed.");
    if (!step.day || endOfDay(step.day) <= now) throw new Error("Choose a reply date that is still ahead.");
  }
  if (step.kind === "resolved" && !step.reply) throw new Error("Write a reply to the donor.");

  const ref = doc(firestore, "donationReports", record.id);
  const recordRef = doc(firestore, "donationRecords", record.id);
  await runTransaction(firestore, async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists()) throw new Error("This report is no longer there.");
    const stored = snap.data();
    const was = statusOf(stored.status);
    if (was === "resolved") throw new Error("Another admin has already answered this report.");
    if (step.kind === "processing" && was !== "submitted") throw new Error("Another admin has already started on this report.");
    if (step.kind === "resolved" && step.outcome === "corrected") {
      const current = (await tx.get(recordRef)).data() ?? {};
      if (!correctedSince({ changedAt: recordChangedAt(current) }, { submittedAt: toIso(stored.submittedAt) })) {
        throw new Error("The record has not been changed since the donor reported it. Edit or cancel it first.");
      }
    }

    const before: Record<string, unknown> = { status: REPORT_STATUS_LABELS[was] };
    const after: Record<string, unknown> = { status: REPORT_STATUS_LABELS[step.kind] };
    const line: DocumentData = { kind: step.kind, text: "", at: Timestamp.fromDate(now) };
    const fields: DocumentData = { status: step.kind, handledBy: adminId, handledAt: serverTimestamp() };
    if (step.kind === "more_time") {
      const dueAt = Timestamp.fromDate(endOfDay(step.day));
      Object.assign(line, { text: step.reason, dueAt });
      Object.assign(fields, { delayReason: step.reason, dueAt });
      before["reply by"] = DAY.format(new Date(toIso(stored.dueAt) ?? now));
      after["reply by"] = DAY.format(endOfDay(step.day));
    }
    if (step.kind === "resolved") {
      Object.assign(line, { text: step.reply, outcome: step.outcome });
      Object.assign(fields, { outcome: step.outcome, reply: step.reply, resolvedAt: serverTimestamp() });
      after.outcome = REPORT_OUTCOME_LABELS[step.outcome];
      after.reply = step.reply;
    }
    fields.log = [...(Array.isArray(stored.log) ? stored.log : []), line];
    stageLogged(tx, ref, fields, {
      actorId: adminId, action: ACTIONS[step.kind], targetType: "donation", targetId: record.id,
      targetLabel: `${record.donorName} · ${record.eventName}`, before, after,
      reason: step.kind === "more_time" ? step.reason : null,
    });
  });

  const message = reportMessage(step, record);
  if (!message) return;
  await notifyUsers([record.userId], { ...message, type: "donation_report", relatedId: record.id, priority: "normal", targetBloodTypes: null });
}
