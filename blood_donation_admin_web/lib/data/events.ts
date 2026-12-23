import {
  collection, doc, getDocs, query, where,
  GeoPoint, Timestamp, serverTimestamp, type DocumentData,
} from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { saveLogged } from "./audit-log";
import { toIso } from "./convert";
import { limitOf, loadLimits } from "./donor-limits";
import { notifyUsers, type NotificationMessage } from "./notifications";
import { sameName, sequenceNumbers } from "@/lib/utils/text";
import { distanceKm, isNearby } from "@/lib/utils/geo";
import { malaysiaDayBounds } from "./event-schedule";

/** Donors living within this distance hear about a new event. */
export const EVENT_NOTIFY_RADIUS_KM = 50;

export type EventStatus = "upcoming" | "ongoing" | "completed" | "cancelled" | "voided";

export interface EventRecord {
  id: string;
  name: string;
  organizer: string;
  description: string;
  location: { lat: number; lng: number };
  locationName: string;
  address: string;
  /** Picked from the postcode list; empty for events made before it. */
  state: string;
  city: string;
  postcode: string;
  startTime: string;
  endTime: string;
  maxCapacity: number | null;
  currentBookings: number;
  /** Only 'cancelled' is ever stored; see derivedStatus for the rest. */
  status: "upcoming" | "cancelled";
  createdBy: string;
  /** Who looks after it: its creator unless handed on. */
  ownerId: string;
  /** When it was created; older events without one count from their start. */
  createdAt?: string;
  /**
   * Voided: made by mistake (a duplicate, a test, the wrong date) before anyone
   * booked. It is stored as cancelled too, so the donor and admin apps hide it,
   * and is left out of every list and report here except the Voided tab. Its
   * number is kept, never reused.
   */
  voided?: boolean;
  voidedAt?: string | null;
  voidedBy?: string | null;
  voidReason?: string | null;
  /** The stored status to go back to if a super admin restores it. */
  statusBeforeVoid?: "upcoming" | "cancelled";
}

export type EventInput = Pick<
  EventRecord,
  "name" | "organizer" | "description" | "location" | "locationName" | "address" | "state" | "city" | "postcode" | "startTime" | "endTime" | "maxCapacity"
>;

export function eventFromDoc(id: string, data: DocumentData): EventRecord {
  const location = data.location as { latitude: number; longitude: number } | undefined;
  return {
    id,
    name: data.name ?? "",
    organizer: data.organizer ?? "",
    description: data.description ?? "",
    location: { lat: location?.latitude ?? 0, lng: location?.longitude ?? 0 },
    locationName: data.locationName ?? "",
    address: data.address ?? "",
    state: data.state ?? "",
    city: data.city ?? "",
    postcode: data.postcode ?? "",
    startTime: toIso(data.startTime) ?? new Date(0).toISOString(),
    endTime: toIso(data.endTime) ?? new Date(0).toISOString(),
    maxCapacity: typeof data.maxCapacity === "number" ? data.maxCapacity : null,
    currentBookings: typeof data.currentBookings === "number" ? data.currentBookings : 0,
    status: data.status === "cancelled" ? "cancelled" : "upcoming",
    createdBy: data.createdBy ?? "",
    ownerId: data.ownerId || data.createdBy || "",
    createdAt: toIso(data.createdAt) ?? undefined,
    voided: data.voided === true,
    voidedAt: toIso(data.voidedAt),
    voidedBy: data.voidedBy ?? null,
    voidReason: data.voidReason ?? null,
    statusBeforeVoid: data.statusBeforeVoid === "cancelled" ? "cancelled" : "upcoming",
  };
}

/** EVT-2026-0005 for each event, by the order they were created in each year. */
export function eventNumbers(events: Pick<EventRecord, "id" | "createdAt" | "startTime">[]): Map<string, string> {
  return sequenceNumbers(events.map((e) => ({ id: e.id, createdAt: e.createdAt ?? e.startTime })), "EVT");
}

/** Nothing moves an event's stored status on as time passes, so it follows the clock. */
export function derivedStatus(event: EventRecord, now: Date = new Date()): EventStatus {
  if (event.voided) return "voided";
  if (event.status === "cancelled") return "cancelled";
  if (now < new Date(event.startTime)) return "upcoming";
  if (now <= new Date(event.endTime)) return "ongoing";
  return "completed";
}

/**
 * An event that needs more promotion: it starts within 3 days, has a capacity,
 * and fewer than 30% of the places are booked.
 */
export function lowBookings(e: EventRecord, now: Date = new Date()): boolean {
  if (e.status === "cancelled" || !e.maxCapacity) return false;
  const start = new Date(e.startTime).getTime();
  if (start <= now.getTime() || start - now.getTime() > 3 * 86_400_000) return false;
  return e.currentBookings / e.maxCapacity < 0.3;
}

/** A new time or place is what booked donors need to hear about. */
export function keyFieldsChanged(original: EventRecord, input: EventInput): boolean {
  const sameTime = (a: string, b: string) => new Date(a).getTime() === new Date(b).getTime();
  return (
    !sameTime(original.startTime, input.startTime) ||
    !sameTime(original.endTime, input.endTime) ||
    original.location.lat !== input.location.lat ||
    original.location.lng !== input.location.lng
  );
}

/** The form's capacity box: empty means no limit. */
export function parseCapacity(text: string): number | null | "invalid" {
  if (!text.trim()) return null;
  const n = Number(text);
  return Number.isInteger(n) && n >= 1 ? n : "invalid";
}

/** The fields the create and edit forms set - never the booking count. */
function formFields(input: EventInput): DocumentData {
  return {
    name: input.name,
    organizer: input.organizer,
    description: input.description,
    location: new GeoPoint(input.location.lat, input.location.lng),
    locationName: input.locationName,
    address: input.address,
    state: input.state,
    city: input.city,
    postcode: input.postcode,
    startTime: Timestamp.fromDate(new Date(input.startTime)),
    endTime: Timestamp.fromDate(new Date(input.endTime)),
    maxCapacity: input.maxCapacity,
  };
}

/**
 * When an event runs, as donors read it - always in Malaysia time, whatever the
 * admin's computer is set to. e.g. "Sat 7 Nov, 09:00–17:00".
 */
export function eventWhen(startIso: string, endIso: string, locale: "en" | "ms"): string {
  const tag = locale === "ms" ? "ms-MY" : "en-GB";
  const zone = "Asia/Kuala_Lumpur";
  const day = new Date(startIso).toLocaleDateString(tag, { timeZone: zone, weekday: "short", day: "numeric", month: "short" });
  const time = (iso: string) =>
    new Date(iso).toLocaleTimeString(tag, { timeZone: zone, hour: "2-digit", minute: "2-digit", hour12: false });
  return `${day.replace(/,/g, "")}, ${time(startIso)}–${time(endIso)}`;
}

/**
 * Sends a notification after a change has already been saved. The change stands
 * either way, so a failure here is reported rather than thrown: an admin told
 * "could not save" would try again and create the event twice.
 */
async function notifyAfterSave(userIds: () => Promise<string[]>, message: NotificationMessage): Promise<boolean> {
  try {
    await notifyUsers(await userIds(), message);
    return true;
  } catch {
    return false;
  }
}

/** Donors with an active booking for the event. */
export async function bookedUserIds(eventId: string): Promise<string[]> {
  const snap = await getDocs(
    query(collection(firestore, "bookings"), where("eventId", "==", eventId), where("status", "==", "booked")),
  );
  return [...new Set(snap.docs.map((d) => d.data().userId as string | undefined).filter((id): id is string => !!id))];
}

/** Why an event cannot be voided (people booked or donated), or null. */
export function voidProblem(booked: number, donations: number): string | null {
  if (booked > 0) return `${booked} ${booked === 1 ? "donor has" : "donors have"} booked. Cancel the event instead, so they are told.`;
  if (donations > 0) return "Donations were recorded at this event, so it took place. It cannot be voided.";
  return null;
}

/** How many are booked and how many donations were recorded, for the void check. */
export async function voidCounts(eventId: string): Promise<{ booked: number; donations: number }> {
  const [booked, records] = await Promise.all([
    getDocs(query(collection(firestore, "bookings"), where("eventId", "==", eventId), where("status", "==", "booked"))),
    getDocs(query(collection(firestore, "donationRecords"), where("eventId", "==", eventId))),
  ]);
  return { booked: booked.docs.length, donations: records.docs.filter((d) => d.data().status !== "cancelled").length };
}

/**
 * Voids an event made by mistake. Checked again here, just before saving, in
 * case someone booked while the dialog was open. No donor is told: nobody
 * booked it.
 */
export async function voidEvent(event: EventRecord, reason: string, adminId: string): Promise<void> {
  const why = reason.trim();
  if (!why) throw new Error("Say why the event is being voided.");
  const { booked, donations } = await voidCounts(event.id);
  const problem = voidProblem(booked, donations);
  if (problem) throw new Error(problem);
  await saveLogged(doc(firestore, "events", event.id), {
    status: "cancelled", voided: true, voidedAt: serverTimestamp(), voidedBy: adminId, voidReason: why, statusBeforeVoid: event.status,
  }, {
    action: "event.void", targetType: "event", targetId: event.id, targetLabel: event.name,
    before: { status: event.status }, after: { status: "voided" }, reason: why,
  });
}

/** Brings a voided event back (super admins only, see firestore.rules). */
export async function unvoidEvent(event: EventRecord, reason: string): Promise<void> {
  const back = event.statusBeforeVoid ?? "upcoming";
  await saveLogged(doc(firestore, "events", event.id), {
    status: back, voided: false, voidedAt: null, voidedBy: null, voidReason: null,
  }, {
    action: "event.unvoid", targetType: "event", targetId: event.id, targetLabel: event.name,
    before: { status: "voided" }, after: { status: back }, reason: reason.trim() || null,
  });
}

/** Pins closer than this are taken to be the same venue. */
const SAME_VENUE_KM = 0.5;

/**
 * Events that would clash with this one: not cancelled, on the same day
 * (Malaysia time) and at the same venue - a pin within 500 m, or the same venue
 * name. `excludeId` leaves out the event being edited. A failed lookup returns
 * nothing, since the check is only a warning.
 */
export async function findClashingEvents(input: EventInput, excludeId?: string): Promise<EventRecord[]> {
  const { dayStart, dayEnd } = malaysiaDayBounds(input.startTime);
  try {
    const snap = await getDocs(query(
      collection(firestore, "events"),
      where("startTime", ">=", Timestamp.fromDate(dayStart)),
      where("startTime", "<", Timestamp.fromDate(dayEnd)),
    ));

    return snap.docs
      .map((d) => eventFromDoc(d.id, d.data()))
      .filter((e) => e.id !== excludeId && e.status !== "cancelled")
      .filter((e) => distanceKm(e.location, input.location) < SAME_VENUE_KM || sameName(e.locationName, input.locationName));
  } catch {
    return [];
  }
}

/** Donors told about a new event: those near it, plus those who never shared a location. */
export async function nearbyDonorIds(at: { lat: number; lng: number }): Promise<string[]> {
  const users = await getDocs(collection(firestore, "users"));
  const limits = await loadLimits();
  return users.docs
    .filter((d) => d.data().accountStatus !== "deactivated" && !limitOf(d.data(), limits)?.deactivated && isNearby(d.data().location, at, EVENT_NOTIFY_RADIUS_KM))
    .map((d) => d.id);
}

/** Saves a new event and tells the donors near it; `notified` is false if that message could not be sent. */
/** Everything an admin can edit on an event, as plain values: enough to restore it from the activity log. */
function formFieldsForLog(e: EventInput): Record<string, unknown> {
  return {
    name: e.name, organizer: e.organizer, description: e.description,
    locationName: e.locationName, address: e.address, state: e.state, city: e.city, postcode: e.postcode,
    location: { lat: e.location.lat, lng: e.location.lng },
    startTime: e.startTime, endTime: e.endTime, maxCapacity: e.maxCapacity,
  };
}

/** An event as it was, from a log entry's values, or null if the entry is too old to hold all of them. */
export function eventInputFromLog(v: Record<string, unknown> | null): EventInput | null {
  if (!v) return null;
  const loc = v.location as { lat?: unknown; lng?: unknown } | undefined;
  if (typeof v.name !== "string" || typeof v.startTime !== "string" || typeof v.endTime !== "string"
    || !loc || typeof loc.lat !== "number" || typeof loc.lng !== "number") return null;
  const str = (k: string) => (typeof v[k] === "string" ? (v[k] as string) : "");
  return {
    name: v.name, organizer: str("organizer"), description: str("description"),
    location: { lat: loc.lat, lng: loc.lng }, locationName: str("locationName"), address: str("address"),
    state: str("state"), city: str("city"), postcode: str("postcode"),
    startTime: v.startTime, endTime: v.endTime,
    maxCapacity: typeof v.maxCapacity === "number" ? v.maxCapacity : null,
  } as EventInput;
}

export async function createEvent(input: EventInput, adminId: string): Promise<{ id: string; notified: boolean }> {
  const ref = doc(collection(firestore, "events"));
  await saveLogged(ref, {
    ...formFields(input),
    currentBookings: 0,
    status: "upcoming",
    createdBy: adminId,
    ownerId: adminId,
    createdAt: serverTimestamp(),
  }, { action: "event.create", targetType: "event", targetId: ref.id, targetLabel: input.name, after: formFieldsForLog(input) }, "set");
  const notified = await notifyAfterSave(() => nearbyDonorIds(input.location), {
    title: input.name,
    body: `New blood donation event on ${eventWhen(input.startTime, input.endTime, "en")} at ${input.locationName}. ${input.organizer} is hosting.`,
    titleMs: input.name,
    bodyMs: `Acara derma darah baharu pada ${eventWhen(input.startTime, input.endTime, "ms")} di ${input.locationName}. ${input.organizer} menganjurkan.`,
    type: "event",
    relatedId: ref.id,
    priority: "normal",
    targetBloodTypes: null,
  });
  return { id: ref.id, notified };
}

/** Saves the edit; booked donors hear about a new time or place. `notified` is false if that message failed. */
export async function updateEvent(original: EventRecord, input: EventInput, restoredFrom?: string): Promise<{ notified: boolean }> {
  await saveLogged(doc(firestore, "events", original.id), formFields(input), {
    action: restoredFrom ? "event.restore" : "event.edit", targetType: "event", targetId: original.id, targetLabel: input.name,
    before: formFieldsForLog(original), after: { ...formFieldsForLog(input), ...(restoredFrom ? { _restoredFrom: restoredFrom } : {}) },
  });
  if (!keyFieldsChanged(original, input)) return { notified: true };
  const notified = await notifyAfterSave(() => bookedUserIds(original.id), {
    title: `${input.name} — updated`,
    body: `The time or location of your booked event has changed. It is now on ${eventWhen(input.startTime, input.endTime, "en")} at ${input.locationName}.`,
    titleMs: `${input.name} — dikemaskini`,
    bodyMs: `Masa atau lokasi acara yang anda tempah telah berubah. Kini pada ${eventWhen(input.startTime, input.endTime, "ms")} di ${input.locationName}.`,
    type: "event_updated",
    relatedId: original.id,
    priority: "normal",
    targetBloodTypes: null,
  });
  return { notified };
}

/** Cancels the event and tells booked donors; `notified` is false if that message failed. */
export async function cancelEvent(event: EventRecord): Promise<{ notified: boolean }> {
  await saveLogged(doc(firestore, "events", event.id), { status: "cancelled" }, {
    action: "event.cancel", targetType: "event", targetId: event.id, targetLabel: event.name, before: { status: event.status }, after: { status: "cancelled" },
  });
  const notified = await notifyAfterSave(() => bookedUserIds(event.id), {
    title: `${event.name} — cancelled`,
    body: "This event has been cancelled. Your booking is no longer valid.",
    titleMs: `${event.name} — dibatalkan`,
    bodyMs: "Acara ini telah dibatalkan. Tempahan anda tidak lagi sah.",
    type: "event_cancelled",
    relatedId: event.id,
    priority: "normal",
    targetBloodTypes: null,
  });
  return { notified };
}
