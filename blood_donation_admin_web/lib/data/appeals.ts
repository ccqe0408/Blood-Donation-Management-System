import {
  GeoPoint, Timestamp, collection, doc, getDocs, query, runTransaction, serverTimestamp, where, writeBatch, type DocumentData,
} from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { stageLogged } from "./audit-log";
import { toIso } from "./convert";
import { notifyUsers } from "./notifications";
import { isNearby } from "@/lib/utils/geo";
import { joinList, sequenceNumbers, tidySpaces } from "@/lib/utils/text";
import {
  RECOVERY_LOOKBACK_DAYS, canBeAlerted, deferredDonorIds, needsDonationHistory, recoveringDonorIds,
} from "./eligibility";
import { phoneProblem } from "./blood-bank-contact";
import { limitBlocks, limitOf, loadLimits } from "./donor-limits";

/**
 * A blood bank's appeal for a blood type it is short of. Only `closed` is ever
 * stored besides `active`; fulfilled and expired follow from the numbers and
 * the deadline, so they never go stale.
 */
export type AppealStatus = "active" | "fulfilled" | "expired" | "closed";
export type AppealUrgency = "critical" | "high" | "normal";

/**
 * Why donors are asked to come: patients need the blood now (an emergency), or
 * the blood bank is running short of a type (low inventory). Appeals saved
 * before this field existed count as emergencies.
 */
export type AppealType = "emergency" | "low_inventory";

export const APPEAL_TYPE_LABELS: Record<AppealType, string> = {
  emergency: "Emergency",
  low_inventory: "Low inventory",
};

export function parseAppealType(value: unknown): AppealType {
  return value === "low_inventory" ? "low_inventory" : "emergency";
}

/**
 * How to reach the blood bank and when it takes donations, shown to donors with
 * the appeal. Each may be empty; without Malay hours the donor app shows the
 * English ones.
 */
export interface BankContact {
  bankPhone: string;
  hoursEn: string;
  hoursMs: string;
}

export const EMPTY_BANK_CONTACT: BankContact = { bankPhone: "", hoursEn: "", hoursMs: "" };

export function bankContactOf(a: Partial<BankContact>): BankContact {
  return { bankPhone: a.bankPhone ?? "", hoursEn: a.hoursEn ?? "", hoursMs: a.hoursMs ?? "" };
}

export function tidyBankContact(c: BankContact): BankContact {
  return { bankPhone: tidySpaces(c.bankPhone), hoursEn: tidySpaces(c.hoursEn), hoursMs: tidySpaces(c.hoursMs) };
}

/** What is wrong with each field, by name; all may be left empty. */
export function bankContactErrors(c: BankContact): Partial<Record<keyof BankContact, string>> {
  const found: Partial<Record<keyof BankContact, string>> = {};
  const phone = phoneProblem(c.bankPhone);
  if (phone) found.bankPhone = phone;
  if (c.hoursMs.trim() && !c.hoursEn.trim()) found.hoursEn = "Fill in the English hours too.";
  return found;
}

export interface AppealRecord extends Partial<BankContact> {
  id: string;
  bloodType: string;
  /** Donor blood types whose red cells the patients can receive. */
  compatibleBloodTypes: string[];
  hospital: string;
  hospitalAddress: string;
  /** Picked from the postcode list; empty for appeals made before it. */
  state?: string;
  city?: string;
  postcode?: string;
  location: { lat: number; lng: number } | null;
  unitsNeeded: number;
  unitsCollected: number;
  /** Donors who pledged; kept by the user app with each pledge or withdrawal. */
  pledgeCount: number;
  urgency: AppealUrgency;
  appealType: AppealType;
  description: string | null;
  expiredAt: string;
  status: "active" | "closed";
  createdBy: string;
  /** Who looks after it: its creator unless handed on. */
  ownerId: string;
  createdAt: string;
  closedAt: string | null;
  /** Alerts sent to donors, counting the one when it was created. */
  alertCount: number;
  /** When donors were last alerted (the creation time for older appeals). */
  lastAlertAt: string;
  /** When an admin last raised the urgency; a raise allows an alert at once. */
  urgencyRaisedAt: string | null;
  /** Who changed what, oldest first. */
  edits: AppealEdit[];
}

export interface AppealEdit {
  at: string;
  by: string;
  changes: string[];
}

export interface AppealInput {
  bloodType: string;
  hospital: string;
  hospitalAddress: string;
  location: { lat: number; lng: number };
  unitsNeeded: number;
  urgency: AppealUrgency;
  appealType: AppealType;
  description: string;
  expiredAt: string;
}

export interface PledgeRecord {
  userId: string;
  fullName: string;
  bloodType: string;
  plannedDate: string | null;
  pledgedAt: string | null;
}

export const URGENCY_LABELS: Record<AppealUrgency, string> = {
  critical: "Critical",
  high: "Urgent",
  normal: "Normal",
};

/** What each urgency means, shown beside it when an appeal is raised. */
export const URGENCY_HINTS: Record<AppealUrgency, string> = {
  critical: "Needed within hours, e.g. a patient bleeding heavily or stock almost gone.",
  high: "Needed within days, e.g. a planned operation or stock running low.",
  normal: "A routine top-up of stock.",
};

/**
 * The urgency to start with: an emergency is critical; a low-inventory appeal is
 * critical when stock is at the Low level and urgent otherwise.
 */
export function suggestedUrgency(type: AppealType, stock?: "low" | "medium" | null): AppealUrgency {
  if (type === "emergency") return "critical";
  return stock === "low" ? "critical" : "high";
}

/**
 * Appeal numbers such as APL-2026-0012: counted per year in the order the
 * appeals were created. Appeals are never deleted, so a number never changes.
 * Give it every appeal, not a filtered list.
 */
export function appealNumbers(appeals: Pick<AppealRecord, "id" | "createdAt">[]): Map<string, string> {
  return sequenceNumbers(appeals, "APL");
}

/** Donors further than this from the blood bank are not alerted, unless they never shared a location. */
export const ALERT_RADIUS_KM = 50;

const COMPATIBLE_DONORS: Record<string, string[]> = {
  "A+": ["A+", "A-", "O+", "O-"],
  "A-": ["A-", "O-"],
  "B+": ["B+", "B-", "O+", "O-"],
  "B-": ["B-", "O-"],
  "AB+": ["A+", "A-", "B+", "B-", "AB+", "AB-", "O+", "O-"],
  "AB-": ["A-", "B-", "AB-", "O-"],
  "O+": ["O+", "O-"],
  "O-": ["O-"],
};

export function compatibleDonorTypes(bloodType: string): string[] {
  return COMPATIBLE_DONORS[bloodType] ?? [bloodType];
}

export function appealFromDoc(id: string, data: DocumentData): AppealRecord {
  const loc = data.hospitalLocation;
  const text = (k: keyof BankContact) => (typeof data[k] === "string" ? (data[k] as string) : "");
  return {
    id,
    bloodType: data.bloodType ?? "",
    compatibleBloodTypes: Array.isArray(data.compatibleBloodTypes) ? data.compatibleBloodTypes : [],
    hospital: data.hospital ?? "",
    hospitalAddress: data.hospitalAddress ?? "",
    state: data.state ?? "",
    city: data.city ?? "",
    postcode: data.postcode ?? "",
    bankPhone: text("bankPhone"),
    hoursEn: text("hoursEn"),
    hoursMs: text("hoursMs"),
    location: loc && typeof loc.latitude === "number" ? { lat: loc.latitude, lng: loc.longitude } : null,
    unitsNeeded: typeof data.unitsNeeded === "number" ? data.unitsNeeded : 0,
    unitsCollected: typeof data.unitsCollected === "number" ? data.unitsCollected : 0,
    pledgeCount: typeof data.pledgeCount === "number" ? Math.max(0, data.pledgeCount) : 0,
    urgency: data.urgency === "critical" || data.urgency === "high" ? data.urgency : "normal",
    appealType: parseAppealType(data.appealType),
    description: data.description ?? null,
    expiredAt: toIso(data.expiredAt) ?? new Date(0).toISOString(),
    status: data.status === "closed" ? "closed" : "active",
    createdBy: data.createdBy ?? "",
    ownerId: data.ownerId || data.createdBy || "",
    createdAt: toIso(data.createdAt) ?? new Date(0).toISOString(),
    closedAt: toIso(data.closedAt),
    alertCount: typeof data.alertCount === "number" ? data.alertCount : 1,
    lastAlertAt: toIso(data.lastAlertAt) ?? toIso(data.createdAt) ?? new Date(0).toISOString(),
    urgencyRaisedAt: toIso(data.urgencyRaisedAt),
    edits: Array.isArray(data.editLog)
      ? data.editLog.map((e: DocumentData) => ({
        at: toIso(e.at) ?? new Date(0).toISOString(),
        by: typeof e.by === "string" ? e.by : "",
        changes: Array.isArray(e.changes) ? e.changes.filter((c: unknown): c is string => typeof c === "string") : [],
      }))
      : [],
  };
}

export function pledgeFromDoc(data: DocumentData): PledgeRecord {
  return {
    userId: data.userId ?? "",
    fullName: data.fullName ?? "",
    bloodType: data.bloodType ?? "",
    plannedDate: toIso(data.plannedDate),
    pledgedAt: toIso(data.pledgedAt),
  };
}

/** How each status reads on screen. */
export const APPEAL_STATUS_LABELS: Record<AppealStatus, string> = {
  active: "Active",
  fulfilled: "Fulfilled",
  expired: "Expired",
  closed: "Closed",
};

/** Same rules as the mobile apps' AppealModel.displayStatus. */
export function displayStatus(appeal: AppealRecord, now: Date = new Date()): AppealStatus {
  if (appeal.status === "closed") return "closed";
  if (appeal.unitsNeeded > 0 && appeal.unitsCollected >= appeal.unitsNeeded) return "fulfilled";
  if (new Date(appeal.expiredAt) < now) return "expired";
  return "active";
}

const DAY_MS = 86_400_000;

/**
 * An active appeal that may not make it: its deadline is within 3 days and
 * less than half of the units have been donated.
 */
export function needsAttention(appeal: AppealRecord, now: Date = new Date()): boolean {
  if (displayStatus(appeal, now) !== "active") return false;
  const left = new Date(appeal.expiredAt).getTime() - now.getTime();
  const share = appeal.unitsNeeded > 0 ? appeal.unitsCollected / appeal.unitsNeeded : 0;
  return left <= 3 * DAY_MS && share < 0.5;
}

export function countActive(appeals: AppealRecord[], now: Date = new Date()): number {
  return appeals.filter((a) => displayStatus(a, now) === "active").length;
}

export { distanceKm } from "@/lib/utils/geo";

/** Whole number of units from the form, or null when it is not one. */
export function parseUnits(text: string): number | null {
  const n = Number(text);
  return Number.isInteger(n) && n >= 1 && n <= 500 ? n : null;
}

/**
 * Donors who can act on an appeal: a compatible blood type, the right age, not
 * recovering from a donation or deferred on site (under this account or an
 * earlier one with the same IC or passport), and near the blood bank (a donor who never shared
 * a location is kept, since their distance is unknown). Returns each donor's blood type.
 */
async function reachableDonors(compatible: string[], at: { lat: number; lng: number }): Promise<Map<string, string>> {
  const donors = await getDocs(query(collection(firestore, "users"), where("bloodType", "in", compatible)));
  const now = new Date();
  const cutoff = new Date(now.getTime() - RECOVERY_LOOKBACK_DAYS * 24 * 60 * 60 * 1000);
  const recent = await getDocs(query(collection(firestore, "donationRecords"), where("donationDate", ">", Timestamp.fromDate(cutoff))));
  const recovering = recoveringDonorIds(recent.docs.map((d) => d.data()), now);
  const deferrals = await getDocs(query(collection(firestore, "deferrals"), where("status", "==", "active")));
  const deferred = deferredDonorIds(deferrals.docs.map((d) => d.data()), now);
  // Over 60 only a donor who has given before qualifies; look up just those few.
  const gaveBefore = new Set<string>();
  await Promise.all(donors.docs.filter((d) => needsDonationHistory(d.data(), now)).map(async (d) => {
    const records = await getDocs(query(collection(firestore, "donationRecords"), where("userId", "==", d.id)));
    if (records.docs.some((r) => r.data().status !== "cancelled")) gaveBefore.add(d.id);
  }));
  const limits = await loadLimits();
  const reachable = new Map<string, string>();
  for (const d of donors.docs) {
    if (recovering.has(d.id) || deferred.has(d.id)) continue;
    if (!canBeAlerted(d.data(), now, gaveBefore.has(d.id))) continue;
    const limit = limitOf(d.data(), limits);
    if (limit && (limit.deactivated || limitBlocks(limit, now))) continue;
    if (isNearby(d.data().location, at, ALERT_RADIUS_KM)) reachable.set(d.id, d.data().bloodType);
  }
  return reachable;
}

/**
 * For each donor to alert, the appeal blood types they can give to (in the
 * order asked). An O- donor asked for A+, B+ and O- gets all three; an A+
 * donor only A+.
 */
export type AlertPlan = Map<string, string[]>;

/** Works out who will be alerted, so the admin can see how many before sending. */
export async function planAppealAlerts(bloodTypes: string[], at: { lat: number; lng: number }): Promise<AlertPlan> {
  const union = [...new Set(bloodTypes.flatMap(compatibleDonorTypes))];
  const donors = await reachableDonors(union, at);
  const plan: AlertPlan = new Map();
  for (const [id, donorType] of donors) {
    const helps = bloodTypes.filter((t) => compatibleDonorTypes(t).includes(donorType));
    if (helps.length > 0) plan.set(id, helps);
  }
  return plan;
}

/** What one appeal form asks for: the shared details and one line per blood type. */
export interface AppealDraft extends Omit<AppealInput, "bloodType" | "unitsNeeded">, Partial<BankContact> {
  lines: { bloodType: string; unitsNeeded: number }[];
  /** Picked from the postcode list. */
  state?: string;
  city?: string;
  postcode?: string;
}

function alertTitle(urgency: AppealUrgency, types: string, locale: "en" | "ms"): string {
  if (locale === "ms") {
    const prefix = urgency === "critical" ? "Kritikal: " : urgency === "high" ? "Segera: " : "";
    return `${prefix}Darah ${types} Diperlukan`;
  }
  const prefix = urgency === "critical" ? "Critical: " : urgency === "high" ? "Urgent: " : "";
  return `${prefix}${types} Blood Needed`;
}

/** The alert text for a donor who can help with [types]. */
export function appealAlertMessage(draft: AppealDraft, types: string[]): { title: string; body: string; titleMs: string; bodyMs: string } {
  const en = joinList(types);
  const ms = joinList(types, "dan");
  const units = types.length === 1 ? draft.lines.find((l) => l.bloodType === types[0])?.unitsNeeded : undefined;
  const needs = units ? ` and needs ${units} donors` : "";
  const needsMs = units ? ` dan memerlukan ${units} penderma` : "";
  const low = draft.appealType === "low_inventory";
  return {
    title: alertTitle(draft.urgency, en, "en"),
    body: low
      ? `${draft.hospital} is running low on ${en} blood${needs}. Your blood type can help.`
      : `${draft.hospital} urgently needs ${en} blood for patients${needs}. Your blood type can help.`,
    titleMs: alertTitle(draft.urgency, ms, "ms"),
    bodyMs: low
      ? `Stok darah ${ms} di ${draft.hospital} semakin berkurangan${needsMs}. Jenis darah anda boleh membantu.`
      : `${draft.hospital} memerlukan darah ${ms} segera untuk pesakit${needsMs}. Jenis darah anda boleh membantu.`,
  };
}

/**
 * Saves one appeal per blood type (each with its own progress), then sends
 * each donor a single alert naming only the types they can give. Returns the
 * new appeal ids in the order of the lines.
 */
export async function createAppeals(draft: AppealDraft, plan: AlertPlan, adminId: string): Promise<string[]> {
  const batch = writeBatch(firestore);
  const ids = new Map<string, string>();
  for (const line of draft.lines) {
    const ref = doc(collection(firestore, "emergencyAppeals"));
    ids.set(line.bloodType, ref.id);
    stageLogged(batch, ref, {
      bloodType: line.bloodType,
      compatibleBloodTypes: compatibleDonorTypes(line.bloodType),
      hospital: draft.hospital,
      hospitalAddress: draft.hospitalAddress,
      state: draft.state ?? null,
      city: draft.city ?? null,
      postcode: draft.postcode ?? null,
      bankPhone: draft.bankPhone || null,
      hoursEn: draft.hoursEn || null,
      hoursMs: draft.hoursMs || null,
      hospitalLocation: new GeoPoint(draft.location.lat, draft.location.lng),
      unitsNeeded: line.unitsNeeded,
      unitsCollected: 0,
      pledgeCount: 0,
      urgency: draft.urgency,
      appealType: draft.appealType,
      description: draft.description || null,
      expiredAt: Timestamp.fromDate(new Date(draft.expiredAt)),
      status: "active",
      createdBy: adminId,
      ownerId: adminId,
      createdAt: serverTimestamp(),
      closedAt: null,
      closedBy: null,
      alertCount: 1,
      lastAlertAt: serverTimestamp(),
    }, {
      action: "appeal.create", targetType: "appeal", targetId: ref.id, targetLabel: `${line.bloodType} appeal · ${draft.hospital}`,
      after: { bloodType: line.bloodType, unitsNeeded: line.unitsNeeded, urgency: draft.urgency, hospital: draft.hospital, expiredAt: draft.expiredAt, donorsAlerted: plan.size },
    }, "set");
  }
  await batch.commit();

  // Donors who can give the same set of types share one notification.
  const groups = new Map<string, { types: string[]; donors: string[] }>();
  for (const [donor, types] of plan) {
    const key = types.join(",");
    const group = groups.get(key) ?? { types, donors: [] };
    group.donors.push(donor);
    groups.set(key, group);
  }
  for (const { types, donors } of groups.values()) {
    await notifyUsers(donors, {
      ...appealAlertMessage(draft, types),
      type: "emergency",
      relatedId: ids.get(types[0])!,
      priority: draft.urgency === "normal" ? "normal" : "high",
      targetBloodTypes: [...new Set(types.flatMap(compatibleDonorTypes))],
    });
  }
  return draft.lines.map((l) => ids.get(l.bloodType)!);
}

/** Closes an open appeal and tells the donors who pledged not to come. */
export async function closeAppeal(appeal: AppealRecord, adminId: string, reason: string | null = null): Promise<void> {
  const ref = doc(firestore, "emergencyAppeals", appeal.id);
  await runTransaction(firestore, async (tx) => {
    const snap = await tx.get(ref);
    if (!snap.exists() || snap.data().status === "closed") throw new Error("This appeal is already closed.");
    stageLogged(tx, ref, { status: "closed", closedAt: serverTimestamp(), closedBy: adminId }, {
      action: "appeal.close", targetType: "appeal", targetId: appeal.id, targetLabel: `${appeal.bloodType} appeal · ${appeal.hospital}`,
      before: { status: appeal.status, unitsCollected: appeal.unitsCollected, unitsNeeded: appeal.unitsNeeded }, after: { status: "closed" },
      reason,
    });
  });
  const pledges = await getDocs(collection(firestore, "emergencyAppeals", appeal.id, "pledges"));
  await notifyUsers(pledges.docs.map((d) => d.id), {
    title: `${appeal.bloodType} appeal closed`,
    body: `${appeal.hospital} no longer needs donors for this appeal. Thank you for offering to help.`,
    titleMs: `Rayuan ${appeal.bloodType} ditutup`,
    bodyMs: `${appeal.hospital} tidak lagi memerlukan penderma untuk rayuan ini. Terima kasih kerana sudi membantu.`,
    type: "emergency_closed",
    relatedId: appeal.id,
    priority: "normal",
    targetBloodTypes: null,
  });
}
