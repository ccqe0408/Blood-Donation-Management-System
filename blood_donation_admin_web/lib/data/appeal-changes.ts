import {
  GeoPoint, Timestamp, arrayUnion, collection, doc, getDocs, query, runTransaction, serverTimestamp, where,
  type DocumentData,
} from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { saveLogged, stageLogged } from "./audit-log";
import { notifyUsers } from "./notifications";
import {
  APPEAL_TYPE_LABELS, URGENCY_LABELS, appealFromDoc, bankContactErrors, bankContactOf, compatibleDonorTypes, displayStatus, planAppealAlerts,
  type AppealRecord, type AppealType, type AppealUrgency, type BankContact,
} from "./appeals";
import { sameName } from "@/lib/utils/text";

const HOUR_MS = 3_600_000;
const URGENCY_RANK: Record<AppealUrgency, number> = { normal: 0, high: 1, critical: 2 };

/** How often, and how many times in all, donors may be alerted about one appeal. */
export const ALERT_RULES: Record<AppealUrgency, { cooldownHours: number; maxAlerts: number }> = {
  critical: { cooldownHours: 3, maxAlerts: 5 },
  high: { cooldownHours: 12, maxAlerts: 3 },
  normal: { cooldownHours: 24, maxAlerts: 3 },
};

export interface RealertState {
  allowed: boolean;
  sent: number;
  max: number;
  /** Why it cannot be sent now; empty when it can. */
  reason: string;
  /** When the wait ends, if waiting is the only reason. */
  nextAt: Date | null;
}

/**
 * Whether donors may be alerted again: only for an active appeal, within its
 * limit and after the wait for its urgency. Raising the urgency since the last
 * alert lets the admin send one straight away.
 */
export function realertState(appeal: AppealRecord, now: Date = new Date()): RealertState {
  const { cooldownHours, maxAlerts } = ALERT_RULES[appeal.urgency];
  const base = { sent: appeal.alertCount, max: maxAlerts, nextAt: null };
  if (displayStatus(appeal, now) !== "active") return { ...base, allowed: false, reason: "Only an active appeal can be sent again." };
  if (appeal.alertCount >= maxAlerts) {
    return { ...base, allowed: false, reason: `All ${maxAlerts} alerts for a ${URGENCY_LABELS[appeal.urgency].toLowerCase()} appeal have been sent.` };
  }
  const last = new Date(appeal.lastAlertAt);
  const raisedSince = appeal.urgencyRaisedAt !== null && new Date(appeal.urgencyRaisedAt) > last;
  const nextAt = new Date(last.getTime() + cooldownHours * HOUR_MS);
  if (!raisedSince && now < nextAt) {
    return { ...base, allowed: false, reason: `A ${URGENCY_LABELS[appeal.urgency].toLowerCase()} appeal can be sent again ${cooldownHours} hours after the last alert.`, nextAt };
  }
  return { ...base, allowed: true, reason: "" };
}

/** The next urgency up, or null for a critical appeal. */
export function higherUrgency(urgency: AppealUrgency): AppealUrgency | null {
  return urgency === "normal" ? "high" : urgency === "high" ? "critical" : null;
}

async function pledgedDonorIds(appealId: string): Promise<{ userId: string; plannedDate: string | null }[]> {
  const snap = await getDocs(collection(firestore, "emergencyAppeals", appealId, "pledges"));
  return snap.docs.map((d) => {
    const planned = d.data().plannedDate;
    return { userId: d.id, plannedDate: planned?.toDate ? planned.toDate().toISOString() : null };
  });
}

/**
 * Donors to remind, worked out afresh: compatible, able to donate and nearby
 * now (so donors who have since recovered or signed up are included), less
 * those who pledged or already gave for this appeal.
 */
export async function reminderRecipients(appeal: AppealRecord): Promise<string[]> {
  if (!appeal.location) return [];
  const [plan, pledges, given] = await Promise.all([
    planAppealAlerts([appeal.bloodType], appeal.location),
    pledgedDonorIds(appeal.id),
    getDocs(query(collection(firestore, "donationRecords"), where("appealId", "==", appeal.id))),
  ]);
  const skip = new Set([
    ...pledges.map((p) => p.userId),
    ...given.docs.filter((d) => d.data().status !== "cancelled").map((d) => d.data().userId as string),
  ]);
  return [...plan.keys()].filter((id) => !skip.has(id));
}

export function reminderMessage(appeal: Pick<AppealRecord, "bloodType" | "hospital" | "unitsCollected" | "unitsNeeded">) {
  const left = Math.max(0, appeal.unitsNeeded - appeal.unitsCollected);
  const t = appeal.bloodType;
  return {
    title: `Reminder: ${t} blood still needed`,
    body: `${appeal.hospital} has ${appeal.unitsCollected} of ${appeal.unitsNeeded} donations so far and still needs ${left} more. Your blood type can help.`,
    titleMs: `Peringatan: Darah ${t} masih diperlukan`,
    bodyMs: `${appeal.hospital} telah menerima ${appeal.unitsCollected} daripada ${appeal.unitsNeeded} derma dan masih memerlukan ${left} lagi. Jenis darah anda boleh membantu.`,
  };
}

/**
 * Sends the reminder. The count is taken in a transaction first, so two admins
 * pressing at once cannot both send past the limit.
 */
export async function sendReminder(appeal: AppealRecord, recipients: string[]): Promise<void> {
  const ref = doc(firestore, "emergencyAppeals", appeal.id);
  const latest = await runTransaction(firestore, async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists()) throw new Error("This appeal no longer exists.");
    const current = appealFromDoc(snap.id, snap.data());
    const state = realertState(current);
    if (!state.allowed) throw new Error(state.reason);
    stageLogged(tx, ref, { alertCount: current.alertCount + 1, lastAlertAt: serverTimestamp() }, {
      action: "appeal.resend", targetType: "appeal", targetId: appeal.id, targetLabel: `${current.bloodType} appeal · ${current.hospital}`,
      after: { alertCount: current.alertCount + 1, recipients: recipients.length },
    });
    return current;
  });
  await notifyUsers(recipients, {
    ...reminderMessage(latest),
    type: "emergency",
    relatedId: appeal.id,
    priority: latest.urgency === "normal" ? "normal" : "high",
    targetBloodTypes: compatibleDonorTypes(latest.bloodType),
  });
}

function logEntry(adminId: string, changes: string[]) {
  return arrayUnion({ at: Timestamp.now(), by: adminId, changes });
}

/** Moves the urgency one step up; the shorter wait applies and one alert may go at once. */
export async function raiseUrgency(appeal: AppealRecord, adminId: string): Promise<AppealUrgency> {
  const next = higherUrgency(appeal.urgency);
  if (!next) throw new Error("This appeal is already critical.");
  await saveLogged(doc(firestore, "emergencyAppeals", appeal.id), {
    urgency: next,
    urgencyRaisedAt: serverTimestamp(),
    editLog: logEntry(adminId, [`Urgency ${URGENCY_LABELS[appeal.urgency]} → ${URGENCY_LABELS[next]}`]),
  }, {
    action: "appeal.raise_urgency", targetType: "appeal", targetId: appeal.id, targetLabel: `${appeal.bloodType} appeal · ${appeal.hospital}`,
    before: { urgency: appeal.urgency }, after: { urgency: next },
  });
  return next;
}

const CONTACT_LABELS: Record<keyof BankContact, string> = {
  bankPhone: "Blood bank phone", hoursEn: "Donation hours (English)", hoursMs: "Donation hours (Malay)",
};

/**
 * What an admin may change on an appeal. The blood type is fixed. A phone or
 * hours left out (log entries from before they existed) stay as stored.
 */
export interface AppealEditInput extends Partial<BankContact> {
  appealType: AppealType;
  urgency: AppealUrgency;
  unitsNeeded: number;
  expiredAt: string;
  hospital: string;
  hospitalAddress: string;
  /** Set when the address was picked again; left out, the stored ones stay. */
  state?: string;
  city?: string;
  postcode?: string;
  location: { lat: number; lng: number };
  description: string;
}

export function editInputOf(a: AppealRecord): AppealEditInput {
  return {
    appealType: a.appealType, urgency: a.urgency, unitsNeeded: a.unitsNeeded, expiredAt: a.expiredAt,
    hospital: a.hospital, hospitalAddress: a.hospitalAddress, location: a.location ?? { lat: 0, lng: 0 },
    description: a.description ?? "", ...bankContactOf(a),
  };
}

/** Closed appeals stay as they are; a fulfilled one may only ask for more units. */
export function editMode(appeal: AppealRecord, now: Date = new Date()): "full" | "units" | "none" {
  const status = displayStatus(appeal, now);
  if (status === "closed") return "none";
  return status === "fulfilled" ? "units" : "full";
}

const shortDate = (iso: string) =>
  new Date(iso).toLocaleString("en-GB", { day: "numeric", month: "short", hour: "numeric", minute: "2-digit" });

function placeChanged(a: AppealRecord, input: AppealEditInput): boolean {
  const moved = !a.location || a.location.lat !== input.location.lat || a.location.lng !== input.location.lng;
  return moved || !sameName(a.hospital, input.hospital) || !sameName(a.hospitalAddress, input.hospitalAddress);
}

/** The edit described for the history, e.g. "Units 10 → 12". Empty when nothing changed. */
export function describeChanges(a: AppealRecord, input: AppealEditInput): string[] {
  const changes: string[] = [];
  if (a.appealType !== input.appealType) changes.push(`Type ${APPEAL_TYPE_LABELS[a.appealType]} → ${APPEAL_TYPE_LABELS[input.appealType]}`);
  if (a.urgency !== input.urgency) changes.push(`Urgency ${URGENCY_LABELS[a.urgency]} → ${URGENCY_LABELS[input.urgency]}`);
  if (a.unitsNeeded !== input.unitsNeeded) changes.push(`Units ${a.unitsNeeded} → ${input.unitsNeeded}`);
  if (new Date(a.expiredAt).getTime() !== new Date(input.expiredAt).getTime()) {
    changes.push(`Deadline ${shortDate(a.expiredAt)} → ${shortDate(input.expiredAt)}`);
  }
  if (a.hospital !== input.hospital) changes.push(`Blood bank ${a.hospital} → ${input.hospital}`);
  if (a.hospitalAddress !== input.hospitalAddress) changes.push("Address changed");
  if (!a.location || a.location.lat !== input.location.lat || a.location.lng !== input.location.lng) changes.push("Map pin moved");
  for (const k of Object.keys(CONTACT_LABELS) as (keyof BankContact)[]) {
    const from = a[k] || "", to = input[k];
    if (to !== undefined && to !== from) changes.push(`${CONTACT_LABELS[k]} ${from || "(none)"} → ${to || "(none)"}`);
  }
  if ((a.description ?? "") !== input.description) changes.push("Notes changed");
  return changes;
}

/** What is wrong with the edit, or null when it can be saved. */
export function editError(a: AppealRecord, input: AppealEditInput, now: Date = new Date()): string | null {
  const mode = editMode(a, now);
  if (mode === "none") return "A closed appeal cannot be edited.";
  if (!Number.isInteger(input.unitsNeeded) || input.unitsNeeded < 1 || input.unitsNeeded > 500) {
    return "Units needed must be a whole number from 1 to 500.";
  }
  if (input.unitsNeeded < a.unitsCollected) return `Units needed cannot be less than the ${a.unitsCollected} already donated.`;
  if (mode === "units") {
    if (input.unitsNeeded <= a.unitsCollected) return "This appeal is fulfilled. To reopen it, ask for more units than have been donated.";
    return null;
  }
  const deadlineMoved = new Date(a.expiredAt).getTime() !== new Date(input.expiredAt).getTime();
  if (Number.isNaN(new Date(input.expiredAt).getTime())) return "Enter a deadline.";
  if (deadlineMoved && new Date(input.expiredAt) <= now) return "The new deadline must be in the future.";
  if (!input.hospital.trim() || !input.hospitalAddress.trim()) return "Fill in the blood bank and its address.";
  return Object.values(bankContactErrors(bankContactOf({ ...a, ...input })))[0] ?? null;
}

export interface PledgerNotice {
  userIds: string[];
  title: string;
  body: string;
  titleMs: string;
  bodyMs: string;
}

/**
 * Which donors who pledged need to hear about the edit: all of them when the
 * place changes; those planning to come after a deadline brought forward.
 * Other changes (units, notes, urgency, a later deadline) are not sent.
 */
export function pledgerNotices(
  a: AppealRecord,
  input: AppealEditInput,
  pledges: { userId: string; plannedDate: string | null }[],
): PledgerNotice[] {
  const t = a.bloodType;
  const newEnd = new Date(input.expiredAt);
  const earlier = newEnd < new Date(a.expiredAt);
  const endText = shortDate(input.expiredAt);
  const endTextMs = newEnd.toLocaleString("ms-MY", { day: "numeric", month: "short", hour: "numeric", minute: "2-digit" });
  const notices: PledgerNotice[] = [];
  const moved = placeChanged(a, input);
  if (moved && pledges.length > 0) {
    notices.push({
      userIds: pledges.map((p) => p.userId),
      title: `${t} appeal: new place to donate`,
      body: `The ${t} appeal you pledged to has moved. Please go to ${input.hospital}, ${input.hospitalAddress}.${earlier ? ` It now ends on ${endText}.` : ""}`,
      titleMs: `Rayuan ${t}: tempat derma baharu`,
      bodyMs: `Rayuan ${t} yang anda janjikan telah berpindah. Sila pergi ke ${input.hospital}, ${input.hospitalAddress}.${earlier ? ` Ia kini tamat pada ${endTextMs}.` : ""}`,
    });
  }
  if (!moved && earlier) {
    const late = pledges.filter((p) => p.plannedDate && new Date(p.plannedDate) > newEnd).map((p) => p.userId);
    if (late.length > 0) {
      notices.push({
        userIds: late,
        title: `${t} appeal: earlier deadline`,
        body: `The ${t} appeal you pledged to now ends on ${endText}, before the day you planned to come. Please come by then if you can.`,
        titleMs: `Rayuan ${t}: tarikh akhir lebih awal`,
        bodyMs: `Rayuan ${t} yang anda janjikan kini tamat pada ${endTextMs}, sebelum hari yang anda rancang. Sila datang sebelum itu jika boleh.`,
      });
    }
  }
  return notices;
}

/** Looks up who pledged and works out the notices, for the confirm screen. */
export async function planEditNotices(a: AppealRecord, input: AppealEditInput): Promise<PledgerNotice[]> {
  return pledgerNotices(a, input, await pledgedDonorIds(a.id));
}

/**
 * Saves the edit with a line in the history, then sends the notices worked
 * out on the confirm screen. `notified` is false if the save stood but a notice
 * could not be sent.
 */
export async function updateAppeal(
  a: AppealRecord, input: AppealEditInput, notices: PledgerNotice[], adminId: string, restoredFrom?: string,
): Promise<{ notified: boolean }> {
  const error = editError(a, input);
  if (error) throw new Error(error);
  const changes = describeChanges(a, input);
  if (changes.length === 0) return { notified: true };
  const fields: DocumentData = {
    appealType: input.appealType,
    urgency: input.urgency,
    unitsNeeded: input.unitsNeeded,
    expiredAt: Timestamp.fromDate(new Date(input.expiredAt)),
    hospital: input.hospital,
    hospitalAddress: input.hospitalAddress,
    ...(input.state ? { state: input.state, city: input.city ?? null, postcode: input.postcode ?? null } : {}),
    ...Object.fromEntries((Object.keys(CONTACT_LABELS) as (keyof BankContact)[])
      .filter((k) => input[k] !== undefined).map((k) => [k, input[k] || null])),
    hospitalLocation: new GeoPoint(input.location.lat, input.location.lng),
    description: input.description || null,
    editLog: logEntry(adminId, changes),
  };
  if (URGENCY_RANK[input.urgency] > URGENCY_RANK[a.urgency]) fields.urgencyRaisedAt = serverTimestamp();
  await saveLogged(doc(firestore, "emergencyAppeals", a.id), fields, {
    action: restoredFrom ? "appeal.restore" : "appeal.edit", targetType: "appeal", targetId: a.id, targetLabel: `${a.bloodType} appeal · ${a.hospital}`,
    before: { ...editInputOf(a), ...(a.state ? { state: a.state, city: a.city ?? "", postcode: a.postcode ?? "" } : {}) } as unknown as Record<string, unknown>,
    after: { ...input, changes, ...(restoredFrom ? { _restoredFrom: restoredFrom } : {}) } as unknown as Record<string, unknown>,
  });
  try {
    for (const n of notices) {
      await notifyUsers(n.userIds, {
        title: n.title, body: n.body, titleMs: n.titleMs, bodyMs: n.bodyMs,
        type: "emergency", relatedId: a.id, priority: "normal", targetBloodTypes: null,
      });
    }
    return { notified: true };
  } catch {
    return { notified: false };
  }
}
