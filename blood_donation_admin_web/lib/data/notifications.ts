import { collection, doc, serverTimestamp, writeBatch, type DocumentData, type DocumentReference } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { currentActorId, saveLogged } from "./audit-log";
import { toIso } from "./convert";

/** The shared notification document, in the shape the mobile apps read. */
export interface NotificationMessage {
  title: string;
  body: string;
  titleMs: string;
  bodyMs: string;
  type: string;
  relatedId: string;
  priority: "high" | "normal";
  targetBloodTypes: string[] | null;
  /** On a correction: the notice it corrects. */
  correctionOf?: string;
}

const BATCH_LIMIT = 500;

/**
 * Writes one shared notification and delivers it to each user's
 * notifications subcollection - the same documents the mobile admin app
 * writes. In-app only: push delivery needs Cloud Functions, which this
 * project does not deploy.
 *
 * Who it went to, who sent it and what it was about are kept in
 * notificationRecipients (admins only), so a notice sent by mistake can be
 * withdrawn and corrected for exactly those donors. Returns the notice's id,
 * or null when there was nobody to send to.
 */
export async function notifyUsers(userIds: string[], message: NotificationMessage): Promise<string | null> {
  if (userIds.length === 0) return null;
  const shared = doc(collection(firestore, "notifications"));
  const writes: [DocumentReference, DocumentData][] = [
    [shared, { ...message, createdAt: serverTimestamp() }],
    [doc(firestore, "notificationRecipients", shared.id), {
      relatedId: message.relatedId, type: message.type, title: message.title,
      userIds, count: userIds.length, sentBy: currentActorId(), sentAt: serverTimestamp(),
    }],
    ...userIds.map((uid): [DocumentReference, DocumentData] => [
      doc(firestore, "users", uid, "notifications", shared.id),
      { read: false, receivedAt: serverTimestamp() },
    ]),
  ];
  for (let i = 0; i < writes.length; i += BATCH_LIMIT) {
    const batch = writeBatch(firestore);
    for (const [ref, data] of writes.slice(i, i + BATCH_LIMIT)) batch.set(ref, data);
    await batch.commit();
  }
  return shared.id;
}

/** A notice as the appeal and event pages list it. */
export interface SentNotice {
  id: string;
  title: string;
  body: string;
  type: string;
  relatedId: string;
  sentAt: string | null;
  /** Unknown (null) for notices sent before recipients were recorded, or by the admin app. */
  sentBy: string | null;
  userIds: string[] | null;
  withdrawn: boolean;
  withdrawnAt: string | null;
  withdrawReason: string | null;
  correctionId: string | null;
  correctionOf: string | null;
}

/** Joins a shared notification with its recipients record, if there is one. */
export function sentNoticeFrom(id: string, shared: DocumentData, recipients: DocumentData | null): SentNotice {
  return {
    id,
    title: shared.title ?? "",
    body: shared.body ?? "",
    type: shared.type ?? "",
    relatedId: shared.relatedId ?? "",
    sentAt: toIso(shared.createdAt) ?? toIso(recipients?.sentAt),
    sentBy: recipients?.sentBy || null,
    userIds: Array.isArray(recipients?.userIds) ? (recipients!.userIds as string[]) : null,
    withdrawn: shared.withdrawn === true,
    withdrawnAt: toIso(shared.withdrawnAt),
    withdrawReason: shared.withdrawReason ?? null,
    correctionId: shared.correctionId ?? null,
    correctionOf: shared.correctionOf ?? null,
  };
}

/** Why a notice cannot be withdrawn, or null. */
export function withdrawProblem(n: SentNotice): string | null {
  if (n.withdrawn) return "Already withdrawn.";
  if (n.correctionOf) return "This is a correction.";
  if (!n.userIds) return "Sent before the console kept who received each notice, so it cannot be withdrawn here.";
  return null;
}

export interface Correction {
  title: string;
  body: string;
  titleMs: string;
  bodyMs: string;
}

/** The correction's starting text, for the admin to adjust. */
export function correctionTemplate(notices: Pick<SentNotice, "title">[]): Correction {
  const what = notices.length === 1 ? `"${notices[0].title}"` : `the ${notices.length} earlier notices`;
  const whatMs = notices.length === 1 ? `"${notices[0].title}"` : `${notices.length} notis sebelum ini`;
  return {
    title: "Correction: please ignore the earlier notice",
    body: `${what} was sent by mistake. Please ignore it. We are sorry for any confusion.`,
    titleMs: "Pembetulan: sila abaikan notis sebelum ini",
    bodyMs: `${whatMs} telah dihantar secara tidak sengaja. Sila abaikan. Kami memohon maaf atas sebarang kekeliruan.`,
  };
}

/**
 * Withdraws notices sent by mistake: one correction goes to everyone who got
 * any of them, then each is marked withdrawn (the donor app greys it out and
 * links the correction). Each withdrawal is logged against the appeal or
 * event, with the reason.
 */
export async function withdrawNotices(
  notices: SentNotice[], reason: string, correction: Correction, about: { targetType: "appeal" | "event"; targetLabel: string },
): Promise<{ withdrawn: number; told: number }> {
  const why = reason.trim();
  if (!why) throw new Error("Say why the notice is being withdrawn.");
  if (!correction.title.trim() || !correction.body.trim()) throw new Error("Write the correction donors will get.");
  const open = notices.filter((n) => withdrawProblem(n) === null);
  if (open.length === 0) throw new Error("There is nothing here that can be withdrawn.");
  const recipients = [...new Set(open.flatMap((n) => n.userIds ?? []))];
  const correctionId = await notifyUsers(recipients, {
    title: correction.title.trim(), body: correction.body.trim(),
    titleMs: correction.titleMs.trim() || correction.title.trim(), bodyMs: correction.bodyMs.trim() || correction.body.trim(),
    type: "correction", relatedId: open[0].relatedId, priority: "normal", targetBloodTypes: null, correctionOf: open[0].id,
  });
  for (const n of open) {
    await saveLogged(doc(firestore, "notifications", n.id), {
      withdrawn: true, withdrawnAt: serverTimestamp(), withdrawnBy: currentActorId(), withdrawReason: why, correctionId,
    }, {
      action: "notice.withdraw", targetType: about.targetType, targetId: n.relatedId, targetLabel: about.targetLabel,
      before: { notice: n.title, sentTo: n.userIds?.length ?? 0 }, after: { withdrawn: true, correction: correction.title.trim() },
      reason: why,
    });
  }
  return { withdrawn: open.length, told: recipients.length };
}
