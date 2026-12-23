import { collection, doc, getDoc, getDocs, increment, query, runTransaction, serverTimestamp, where, writeBatch } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { logInBatch, stageLogged } from "./audit-log";
import { loadEntries, prepareLimit } from "./donor-limits";
import { notifyUsers, type NotificationMessage } from "./notifications";
import type { DonorRecord } from "./donors";

/**
 * What staff can do to a donor from the web console. Every action says why,
 * goes into the activity log in the same batch as the change, and tells the
 * donor. Name, phone and address stay the donor's to change in the app.
 */

export type LabKind = "confirm" | "correct" | "undo";

type Message = Pick<NotificationMessage, "title" | "body" | "titleMs" | "bodyMs">;

/**
 * What the donor is told about their lab blood type:
 * - confirm: the first lab result (same as or different from what they entered);
 * - correct: a confirmed type was wrong (e.g. entered for the wrong person);
 * - undo: a confirmation made in error is withdrawn until the lab result is in.
 */
export function labMessage(kind: LabKind, bloodType: string, previous: string): Message {
  if (kind === "undo") {
    return {
      title: "Blood Type Waiting for Lab Result",
      body: `The blood type confirmation on your profile was made in error and has been withdrawn. Your profile shows the blood type you entered (${bloodType}) until the lab result is in.`,
      titleMs: "Jenis Darah Menunggu Keputusan Makmal",
      bodyMs: `Pengesahan jenis darah pada profil anda dibuat secara tersilap dan telah ditarik balik. Profil anda menunjukkan jenis darah yang anda masukkan (${bloodType}) sehingga keputusan makmal diterima.`,
    };
  }
  if (kind === "correct") {
    return {
      title: "Correction: Your Blood Type",
      body: `Correction: the blood type we told you before was wrong. Your blood type is ${bloodType}. We are sorry for the confusion.`,
      titleMs: "Pembetulan: Jenis Darah Anda",
      bodyMs: `Pembetulan: jenis darah yang dimaklumkan sebelum ini adalah salah. Jenis darah anda ialah ${bloodType}. Kami memohon maaf atas kekeliruan ini.`,
    };
  }
  if (bloodType === previous || !previous) {
    return {
      title: "Blood Type Confirmed",
      body: `The blood bank has confirmed your blood type: ${bloodType}.`,
      titleMs: "Jenis Darah Disahkan",
      bodyMs: `Pusat darah telah mengesahkan jenis darah anda: ${bloodType}.`,
    };
  }
  return {
    title: "Blood Type Confirmed",
    body: `The blood bank's lab test shows your blood type is ${bloodType}, not ${previous} as entered in your profile. Your profile has been updated.`,
    titleMs: "Jenis Darah Disahkan",
    bodyMs: `Ujian makmal pusat darah menunjukkan jenis darah anda ialah ${bloodType}, bukan ${previous} seperti dalam profil anda. Profil anda telah dikemas kini.`,
  };
}

export interface LabChange {
  donor: Pick<DonorRecord, "id" | "fullName" | "bloodType" | "bloodTypeConfirmed" | "selfReportedBloodType">;
  bloodType: string;
}

/** Which kind of change setting [bloodType] is for this donor. */
export function labKind(donor: LabChange["donor"]): Exclude<LabKind, "undo"> {
  return donor.bloodTypeConfirmed ? "correct" : "confirm";
}

const appealCache = new Map<string, { bloodType: string; compatible: string[] } | null>();
async function appealTypes(id: string) {
  if (!appealCache.has(id)) {
    const snap = await getDoc(doc(firestore, "emergencyAppeals", id));
    const data = snap.exists() ? snap.data() : null;
    appealCache.set(id, data ? { bloodType: data.bloodType ?? "", compatible: Array.isArray(data.compatibleBloodTypes) ? data.compatibleBloodTypes : [] } : null);
  }
  return appealCache.get(id)!;
}

/**
 * Applies lab blood types (first results, corrections or undoing) to donors in
 * one batch per donor: the profile, the donor's donation records (the blood in
 * the bag is what the lab says), each appeal a record counted towards (a unit
 * the appeal cannot use comes off its progress, and goes back on if a later
 * correction makes it usable again), the record history and the activity log.
 * Each donor is then told. Returns how many donors were changed.
 */
export async function applyLabBloodTypes(
  changes: (LabChange & { kind: LabKind })[],
  who: { adminId: string; reason?: string },
): Promise<number> {
  appealCache.clear();
  let done = 0;
  for (const { donor, bloodType, kind } of changes) {
    const previous = donor.bloodType;
    const batch = writeBatch(firestore);
    const reason = who.reason?.trim() || null;
    batch.update(doc(firestore, "users", donor.id), {
      bloodType,
      bloodTypeConfirmed: kind !== "undo",
      bloodTypeConfirmedBy: who.adminId,
      bloodTypeConfirmedAt: serverTimestamp(),
      // What the donor entered is kept from the first lab result on.
      selfReportedBloodType: donor.bloodTypeConfirmed ? donor.selfReportedBloodType ?? previous : previous,
    });
    const records = await getDocs(query(collection(firestore, "donationRecords"), where("userId", "==", donor.id)));
    for (const r of records.docs) {
      const data = r.data();
      if (data.status === "cancelled" || data.bloodType === bloodType) continue;
      const update: Record<string, unknown> = { bloodType, updatedBy: who.adminId, updatedAt: serverTimestamp() };
      const appealId = typeof data.appealId === "string" ? data.appealId : "";
      const appeal = appealId ? await appealTypes(appealId) : null;
      if (appeal) {
        const counted = data.countsTowardAppeal !== false;
        const usable = appeal.compatible.includes(bloodType);
        if (counted && !usable) {
          update.countsTowardAppeal = false;
          update.appealExclusion = `Lab blood type ${bloodType} cannot be given for a ${appeal.bloodType} appeal, so this donation no longer counts towards it.`;
          batch.update(doc(firestore, "emergencyAppeals", appealId), { unitsCollected: increment(-1) });
        } else if (!counted && usable) {
          update.countsTowardAppeal = true;
          update.appealExclusion = null;
          batch.update(doc(firestore, "emergencyAppeals", appealId), { unitsCollected: increment(1) });
        }
      }
      batch.update(r.ref, update);
      batch.set(doc(collection(firestore, "donationRecords", r.id, "history")), {
        action: "edited",
        by: who.adminId,
        at: serverTimestamp(),
        reason: kind === "undo" ? `Lab blood type withdrawn${reason ? `: ${reason}` : ""}` : `Lab blood type ${bloodType}${reason ? `: ${reason}` : ""}`,
        changes: { bloodType: { from: data.bloodType ?? "", to: bloodType } },
      });
    }
    logInBatch(batch, {
      actorId: who.adminId,
      action: kind === "undo" ? "donor.blood_type_undo" : kind === "correct" ? "donor.blood_type_correct" : "donor.blood_type_confirm",
      targetType: "donor",
      targetId: donor.id,
      targetLabel: donor.fullName,
      before: { bloodType: previous, confirmed: donor.bloodTypeConfirmed },
      after: { bloodType, confirmed: kind !== "undo" },
      reason,
    });
    await batch.commit();
    done++;
    await notifyUsers([donor.id], {
      ...labMessage(kind, bloodType, previous),
      type: "blood_type_confirmed",
      relatedId: donor.id,
      priority: "normal",
      targetBloodTypes: null,
    });
  }
  return done;
}

/**
 * Deactivates or reactivates a donor's account, with why; the donor is told
 * either way. It is also held against their IC or passport, so registering
 * again under a new account does not undo it.
 */
export async function setDonorActive(
  donor: Pick<DonorRecord, "id" | "fullName" | "accountStatus">,
  active: boolean,
  who: { adminId: string; reason: string },
): Promise<void> {
  const reason = who.reason.trim();
  if (!reason) throw new Error("Say why.");
  const entries = await loadEntries(donor.id);
  await runTransaction(firestore, async (tx) => {
    const saveLimit = await prepareLimit(tx, donor.id, entries, who.adminId, { deactivated: !active });
    stageLogged(tx, doc(firestore, "users", donor.id), {
      accountStatus: active ? "active" : "deactivated",
      deactivatedAt: serverTimestamp(),
      deactivatedBy: who.adminId,
      deactivationReason: active ? "" : reason,
    }, {
      actorId: who.adminId,
      action: active ? "donor.reactivate" : "donor.deactivate",
      targetType: "donor",
      targetId: donor.id,
      targetLabel: donor.fullName,
      before: { accountStatus: donor.accountStatus },
      after: { accountStatus: active ? "active" : "deactivated" },
      reason,
    });
    saveLimit();
  });
  // Sent after deactivating is still delivered: the donor should know why notices stopped.
  await notifyUsers([donor.id], active
    ? {
      title: "Account Reactivated",
      body: "The blood bank has reactivated your donor account. You will receive event and appeal notices again.",
      titleMs: "Akaun Diaktifkan Semula",
      bodyMs: "Pusat darah telah mengaktifkan semula akaun penderma anda. Anda akan menerima notis acara dan rayuan semula.",
      type: "account_status", relatedId: donor.id, priority: "normal", targetBloodTypes: null,
    }
    : {
      title: "Account Deactivated",
      body: `The blood bank has deactivated your donor account, so you will no longer receive event or appeal notices. Reason: ${reason}. Your donation history is kept. Contact the blood bank if this is a mistake.`,
      titleMs: "Akaun Dinyahaktifkan",
      bodyMs: `Pusat darah telah menyahaktifkan akaun penderma anda, jadi anda tidak akan menerima notis acara atau rayuan lagi. Sebab: ${reason}. Sejarah derma anda disimpan. Hubungi pusat darah jika ini satu kesilapan.`,
      type: "account_status", relatedId: donor.id, priority: "normal", targetBloodTypes: null,
    });
}

/** Opens a call or a WhatsApp chat: Malaysian numbers as stored (+60…, 01…) become international digits. */
export function phoneLinks(mobile: string): { tel: string; whatsapp: string } | null {
  const digits = mobile.replace(/\D/g, "");
  if (digits.length < 9) return null;
  const international = digits.startsWith("60") ? digits : digits.startsWith("0") ? `6${digits}` : `60${digits}`;
  return { tel: `tel:+${international}`, whatsapp: `https://wa.me/${international}` };
}
