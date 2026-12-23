import { describe, it, expect, vi, beforeEach } from "vitest";
import { getDocs, setDoc, updateDoc, where } from "firebase/firestore";
import { notifyUsers } from "@/lib/data/notifications";
import {
  cancelEvent, createEvent, derivedStatus, unvoidEvent, voidEvent, voidProblem, eventFromDoc, eventWhen, findClashingEvents, keyFieldsChanged, updateEvent,
  type EventInput, type EventRecord,
} from "@/lib/data/events";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("@/lib/data/notifications", () => ({ notifyUsers: vi.fn(async () => {}) }));
// Changes are saved with their log entry; here they show as the plain write.
vi.mock("@/lib/data/audit-log", async (orig) => (await import("../helpers/plain-logged-writes")).withPlainLoggedWrites(await orig<object>()));
vi.mock("firebase/firestore", () => ({
  setDoc: vi.fn(async () => {}),
  collection: vi.fn((_db: unknown, path: string) => ({ path })),
  // A new document under a collection gets the id "new-event".
  doc: vi.fn((_db: unknown, ...path: unknown[]) => (typeof path[0] === "string" ? { path: path.join("/") } : { id: "new-event", path: "events/new-event" })),
  query: vi.fn((col: unknown) => col),
  where: vi.fn((field: string, op: string, value: unknown) => ({ field, op, value })),
  updateDoc: vi.fn(async () => {}),
  getDocs: vi.fn(async () => ({ docs: [] })),
  serverTimestamp: vi.fn(() => "SERVER_TIME"),
  Timestamp: { fromDate: (d: Date) => ({ iso: d.toISOString() }) },
  GeoPoint: class { constructor(public latitude: number, public longitude: number) {} },
}));

const ts = (iso: string) => ({ toDate: () => new Date(iso) });
const docs = (rows: { id: string; data: Record<string, unknown> }[]) => ({ docs: rows.map((r) => ({ id: r.id, data: () => r.data })) });

const original: EventRecord = {
  id: "e1", name: "Campus Drive", organizer: "Hospital", description: "", location: { lat: 1.5, lng: 103.7 },
  locationName: "Hall", address: "Skudai, Johor", state: "Johor", city: "Skudai", postcode: "81300", startTime: "2026-11-01T01:00:00.000Z", endTime: "2026-11-01T05:00:00.000Z",
  maxCapacity: 80, currentBookings: 12, status: "upcoming", createdBy: "a1", ownerId: "a1",
};
const input = (changes: Partial<EventInput> = {}): EventInput => ({
  name: original.name, organizer: original.organizer, description: original.description, location: original.location,
  locationName: original.locationName, address: original.address, state: original.state, city: original.city,
  postcode: original.postcode, startTime: original.startTime,
  endTime: original.endTime, maxCapacity: original.maxCapacity, ...changes,
});

beforeEach(() => vi.clearAllMocks());

describe("derivedStatus", () => {
  it("follows the clock unless the event was cancelled", () => {
    expect(derivedStatus(original, new Date("2026-10-31T00:00:00Z"))).toBe("upcoming");
    expect(derivedStatus(original, new Date("2026-11-01T03:00:00Z"))).toBe("ongoing");
    expect(derivedStatus(original, new Date("2026-11-02T00:00:00Z"))).toBe("completed");
    expect(derivedStatus({ ...original, status: "cancelled" }, new Date("2026-10-31T00:00:00Z"))).toBe("cancelled");
  });
});

describe("eventFromDoc", () => {
  it("maps a stored event, defaulting what older documents lack", () => {
    const e = eventFromDoc("e9", {
      name: "Drive", location: { latitude: 3.1, longitude: 101.6 },
      startTime: ts("2026-11-01T01:00:00.000Z"), endTime: ts("2026-11-01T05:00:00.000Z"),
    });
    expect(e.location).toEqual({ lat: 3.1, lng: 101.6 });
    expect(e.startTime).toBe("2026-11-01T01:00:00.000Z");
    expect(e.currentBookings).toBe(0);
    expect(e.maxCapacity).toBeNull();
    expect(e.status).toBe("upcoming");
  });
});

describe("keyFieldsChanged", () => {
  it("is true only for a new time or place", () => {
    expect(keyFieldsChanged(original, input({ name: "Renamed" }))).toBe(false);
    expect(keyFieldsChanged(original, input({ startTime: "2026-11-01T02:00:00.000Z" }))).toBe(true);
    expect(keyFieldsChanged(original, input({ location: { lat: 1.6, lng: 103.7 } }))).toBe(true);
  });
});

describe("createEvent", () => {
  it("stores the event with no bookings and tells every donor", async () => {
    vi.mocked(getDocs).mockResolvedValueOnce(docs([{ id: "u1", data: {} }, { id: "u2", data: {} }]) as never);

    const result = await createEvent(input(), "a1");

    expect(result).toEqual({ id: "new-event", notified: true });
    const saved = vi.mocked(setDoc).mock.calls[0][1] as unknown as Record<string, unknown>;
    expect(saved).toMatchObject({ currentBookings: 0, status: "upcoming", createdBy: "a1", ownerId: "a1", createdAt: "SERVER_TIME", maxCapacity: 80 });
    expect(notifyUsers).toHaveBeenCalledWith(["u1", "u2"], expect.objectContaining({ type: "event", relatedId: "new-event" }));
  });
});

describe("findClashingEvents", () => {
  const stored = (id: string, data: Record<string, unknown>) => ({
    id, data: { name: id, locationName: "Elsewhere", location: { latitude: 3, longitude: 101 }, startTime: ts(original.startTime), endTime: ts(original.endTime), status: "upcoming", ...data },
  });

  it("finds events that day at the same pin or venue name, skipping cancelled ones and the event itself", async () => {
    vi.mocked(getDocs).mockResolvedValueOnce(docs([
      stored("samePin", { location: { latitude: 1.501, longitude: 103.7 } }), // about 110 m away
      stored("sameName", { locationName: " hall " }),
      stored("elsewhere", {}),
      stored("cancelled", { locationName: "Hall", status: "cancelled" }),
      stored("e1", { locationName: "Hall" }),
    ]) as never);

    const clashes = await findClashingEvents(input(), "e1");

    expect(clashes.map((c) => c.id)).toEqual(["samePin", "sameName"]);
    // The Malaysia day of 1 Nov 2026 09:00.
    expect(where).toHaveBeenCalledWith("startTime", ">=", { iso: "2026-10-31T16:00:00.000Z" });
    expect(where).toHaveBeenCalledWith("startTime", "<", { iso: "2026-11-01T16:00:00.000Z" });
  });

  it("gives no warning when the lookup fails", async () => {
    vi.mocked(getDocs).mockRejectedValueOnce(new Error("offline"));
    expect(await findClashingEvents(input())).toEqual([]);
  });
});

describe("who hears about a new event", () => {
  it("tells donors within 50 km and those with no saved location, not those far away", async () => {
    const at = original.location;
    vi.mocked(getDocs).mockResolvedValueOnce(docs([
      { id: "near", data: { location: { latitude: at.lat + 0.1, longitude: at.lng } } }, // about 11 km
      { id: "far", data: { location: { latitude: at.lat + 2, longitude: at.lng } } }, // about 220 km
      { id: "unknown", data: {} },
      { id: "switched-off-before", data: { icPassport: "990101145678" } },
    ]) as never).mockResolvedValueOnce(docs([{ id: "ic_990101145678", data: { deactivated: true } }]) as never);

    await createEvent(input(), "a1");

    expect(notifyUsers).toHaveBeenCalledWith(["near", "unknown"], expect.objectContaining({ type: "event" }));
  });
});

describe("saving when donors cannot be notified", () => {
  it("still reports a new event as created, so it is not created twice", async () => {
    vi.mocked(getDocs).mockResolvedValueOnce(docs([{ id: "u1", data: {} }]) as never);
    vi.mocked(notifyUsers).mockRejectedValueOnce(new Error("offline"));

    await expect(createEvent(input(), "a1")).resolves.toEqual({ id: "new-event", notified: false });
    expect(setDoc).toHaveBeenCalledTimes(1);
  });

  it("still reports an edit and a cancellation as saved", async () => {
    vi.mocked(getDocs).mockRejectedValue(new Error("offline"));

    await expect(updateEvent(original, input({ startTime: "2026-11-01T02:00:00.000Z" }))).resolves.toEqual({ notified: false });
    await expect(cancelEvent(original)).resolves.toEqual({ notified: false });
    vi.mocked(getDocs).mockReset().mockResolvedValue({ docs: [] } as never);
  });
});

describe("eventWhen", () => {
  it("gives the day and hours in Malaysia time, in English and Malay", () => {
    expect(eventWhen("2026-11-07T01:00:00.000Z", "2026-11-07T09:00:00.000Z", "en")).toBe("Sat 7 Nov, 09:00–17:00");
    expect(eventWhen("2026-11-07T01:00:00.000Z", "2026-11-07T09:00:00.000Z", "ms")).toBe("Sab 7 Nov, 09:00–17:00");
  });
});

describe("updateEvent", () => {
  it("saves only the form fields, so bookings made meanwhile are kept", async () => {
    await updateEvent(original, input({ name: "Renamed" }));

    const saved = vi.mocked(updateDoc).mock.calls[0][1] as unknown as Record<string, unknown>;
    expect(saved.name).toBe("Renamed");
    expect(saved).not.toHaveProperty("currentBookings");
    expect(saved).not.toHaveProperty("status");
    expect(notifyUsers).not.toHaveBeenCalled();
  });

  it("tells booked donors when the time changes", async () => {
    vi.mocked(getDocs).mockResolvedValueOnce(docs([{ id: "b1", data: { userId: "u1" } }]) as never);

    await updateEvent(original, input({ startTime: "2026-11-01T02:00:00.000Z" }));

    expect(where).toHaveBeenCalledWith("status", "==", "booked");
    expect(notifyUsers).toHaveBeenCalledWith(["u1"], expect.objectContaining({ type: "event_updated", relatedId: "e1" }));
  });
});

describe("cancelEvent", () => {
  it("marks the event cancelled and tells each booked donor once", async () => {
    vi.mocked(getDocs).mockResolvedValueOnce(docs([
      { id: "b1", data: { userId: "u1" } }, { id: "b2", data: { userId: "u1" } }, { id: "b3", data: { userId: "u2" } },
    ]) as never);

    await cancelEvent(original);

    expect(vi.mocked(updateDoc).mock.calls[0][1]).toEqual({ status: "cancelled" });
    expect(where).toHaveBeenCalledWith("eventId", "==", "e1");
    expect(notifyUsers).toHaveBeenCalledWith(["u1", "u2"], expect.objectContaining({ type: "event_cancelled" }));
  });
});

describe("parseCapacity", () => {
  it("reads an empty box as no limit and rejects anything but a whole number from 1", async () => {
    const { parseCapacity } = await import("@/lib/data/events");
    expect(parseCapacity("")).toBeNull();
    expect(parseCapacity("80")).toBe(80);
    expect(parseCapacity("0")).toBe("invalid");
    expect(parseCapacity("2.5")).toBe("invalid");
    expect(parseCapacity("abc")).toBe("invalid");
  });
});

describe("voiding an event made by mistake", () => {
  it("is only for events nobody booked or donated at", () => {
    expect(voidProblem(0, 0)).toBeNull();
    expect(voidProblem(1, 0)).toMatch("1 donor has booked. Cancel the event instead");
    expect(voidProblem(0, 2)).toMatch("Donations were recorded");
  });

  it("stores it as cancelled with the reason, so the apps hide it, and tells nobody", async () => {
    vi.mocked(getDocs).mockResolvedValueOnce(docs([]) as never).mockResolvedValueOnce(docs([{ id: "r1", data: { status: "cancelled" } }]) as never);
    vi.mocked(notifyUsers).mockClear();
    await voidEvent(original, " Duplicate of EVT-2026-0012 ", "a1");
    expect(updateDoc).toHaveBeenLastCalledWith({ path: "events/e1" }, expect.objectContaining({
      status: "cancelled", voided: true, voidedBy: "a1", voidReason: "Duplicate of EVT-2026-0012", statusBeforeVoid: "upcoming",
    }));
    expect(notifyUsers).not.toHaveBeenCalled();
  });

  it("checks again before saving, in case someone booked meanwhile", async () => {
    vi.mocked(updateDoc).mockClear();
    vi.mocked(getDocs).mockResolvedValueOnce(docs([{ id: "b1", data: { userId: "u1" } }]) as never).mockResolvedValueOnce(docs([]) as never);
    await expect(voidEvent(original, "Test", "a1")).rejects.toThrow("Cancel the event instead");
    await expect(voidEvent(original, " ", "a1")).rejects.toThrow("Say why");
    expect(updateDoc).not.toHaveBeenCalled();
  });

  it("shows as voided, not cancelled, and comes back as it was", async () => {
    const voided = { ...original, status: "cancelled" as const, voided: true, statusBeforeVoid: "upcoming" as const };
    expect(derivedStatus(voided)).toBe("voided");
    expect(eventFromDoc("e1", { status: "cancelled", voided: true, statusBeforeVoid: "upcoming" }).voided).toBe(true);
    await unvoidEvent(voided, "Made in error");
    expect(updateDoc).toHaveBeenLastCalledWith({ path: "events/e1" }, { status: "upcoming", voided: false, voidedAt: null, voidedBy: null, voidReason: null });
  });
});
