import { describe, it, expect, vi, beforeEach, afterEach } from "vitest";
import { getDoc, updateDoc } from "firebase/firestore";
import { notifyUsers } from "@/lib/data/notifications";
import type { AppealRecord } from "@/lib/data/appeals";
import {
  describeChanges, editError, editInputOf, editMode, higherUrgency, pledgerNotices, realertState, reminderMessage,
  sendReminder, updateAppeal,
} from "@/lib/data/appeal-changes";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("@/lib/data/notifications", () => ({ notifyUsers: vi.fn(async () => {}) }));
// Changes are saved with their log entry; here they show as the plain write.
vi.mock("@/lib/data/audit-log", async (orig) => (await import("../helpers/plain-logged-writes")).withPlainLoggedWrites(await orig<object>()));
vi.mock("firebase/firestore", () => ({
  setDoc: vi.fn(async () => {}),
  GeoPoint: class { constructor(public latitude: number, public longitude: number) {} },
  arrayUnion: vi.fn((...items: unknown[]) => ({ arrayUnion: items })),
  collection: vi.fn((_db: unknown, ...path: string[]) => ({ path: path.join("/") })),
  doc: vi.fn((_db: unknown, ...path: string[]) => ({ path: path.join("/") })),
  query: vi.fn((col: unknown) => col),
  where: vi.fn(),
  getDoc: vi.fn(),
  getDocs: vi.fn(async () => ({ docs: [] })),
  updateDoc: vi.fn(async () => {}),
  runTransaction: vi.fn(async (_db: unknown, fn: (tx: unknown) => unknown) => {
    const firestore = await import("firebase/firestore");
    return fn({ get: firestore.getDoc, update: firestore.updateDoc });
  }),
  serverTimestamp: vi.fn(() => "SERVER_TIME"),
  Timestamp: { fromDate: (d: Date) => d, now: () => "NOW" },
}));

const now = new Date("2026-12-14T12:00:00+08:00");
const hoursAgo = (h: number) => new Date(now.getTime() - h * 3_600_000).toISOString();
const inDays = (d: number) => new Date(now.getTime() + d * 86_400_000).toISOString();

function appeal(over: Partial<AppealRecord> = {}): AppealRecord {
  return {
    id: "a1", bloodType: "O-", compatibleBloodTypes: ["O-"], hospital: "Hospital Selayang", hospitalAddress: "Jalan A",
    location: { lat: 3.2, lng: 101.6 }, unitsNeeded: 10, unitsCollected: 3, pledgeCount: 0, urgency: "high",
    appealType: "emergency", description: null, expiredAt: inDays(3), status: "active", createdBy: "x", ownerId: "x",
    createdAt: hoursAgo(48), closedAt: null, alertCount: 1, lastAlertAt: hoursAgo(13), urgencyRaisedAt: null, edits: [], ...over,
  };
}

beforeEach(() => vi.clearAllMocks());

describe("realertState", () => {
  it("allows another alert once the wait for the urgency has passed", () => {
    expect(realertState(appeal(), now)).toEqual(expect.objectContaining({ allowed: true, sent: 1, max: 3 }));
    const waiting = realertState(appeal({ lastAlertAt: hoursAgo(2) }), now);
    expect(waiting.allowed).toBe(false);
    expect(waiting.nextAt?.toISOString()).toBe(new Date(new Date(hoursAgo(2)).getTime() + 12 * 3_600_000).toISOString());
  });

  it("uses 3 hours and 5 alerts for a critical appeal", () => {
    expect(realertState(appeal({ urgency: "critical", lastAlertAt: hoursAgo(4), alertCount: 4 }), now).allowed).toBe(true);
    expect(realertState(appeal({ urgency: "critical", lastAlertAt: hoursAgo(4), alertCount: 5 }), now).allowed).toBe(false);
  });

  it("stops at the limit and for appeals that are not active", () => {
    expect(realertState(appeal({ alertCount: 3 }), now).reason).toMatch("All 3 alerts");
    expect(realertState(appeal({ status: "closed" }), now).allowed).toBe(false);
    expect(realertState(appeal({ unitsCollected: 10 }), now).allowed).toBe(false);
  });

  it("allows one straight away after the urgency was raised", () => {
    expect(realertState(appeal({ urgency: "critical", lastAlertAt: hoursAgo(1), urgencyRaisedAt: hoursAgo(0.5) }), now).allowed).toBe(true);
  });
});

describe("higherUrgency", () => {
  it("goes up one step and stops at critical", () => {
    expect(higherUrgency("normal")).toBe("high");
    expect(higherUrgency("high")).toBe("critical");
    expect(higherUrgency("critical")).toBeNull();
  });
});

describe("reminderMessage", () => {
  it("says how far the appeal has got", () => {
    expect(reminderMessage(appeal())).toEqual(expect.objectContaining({
      title: "Reminder: O- blood still needed",
      body: "Hospital Selayang has 3 of 10 donations so far and still needs 7 more. Your blood type can help.",
      titleMs: "Peringatan: Darah O- masih diperlukan",
    }));
  });
});

describe("sendReminder", () => {
  // The fixtures are dated around [now]; pin the clock so they never go stale.
  beforeEach(() => { vi.useFakeTimers({ toFake: ["Date"] }); vi.setSystemTime(now); });
  afterEach(() => { vi.useRealTimers(); });

  it("counts the alert in a transaction, then reminds the donors", async () => {
    vi.mocked(getDoc).mockResolvedValueOnce({ id: "a1", exists: () => true, data: () => ({
      bloodType: "O-", hospital: "H", unitsNeeded: 10, unitsCollected: 3, urgency: "high", status: "active",
      expiredAt: new Date(inDays(3)), createdAt: new Date(hoursAgo(48)), alertCount: 1, lastAlertAt: new Date(hoursAgo(24)),
    }) } as never);

    await sendReminder(appeal(), ["d1", "d2"]);

    expect(vi.mocked(updateDoc).mock.calls[0][1]).toEqual({ alertCount: 2, lastAlertAt: "SERVER_TIME" });
    expect(notifyUsers).toHaveBeenCalledWith(["d1", "d2"], expect.objectContaining({ type: "emergency", relatedId: "a1", priority: "high" }));
  });

  it("refuses when another admin just sent one", async () => {
    vi.mocked(getDoc).mockResolvedValueOnce({ id: "a1", exists: () => true, data: () => ({
      bloodType: "O-", unitsNeeded: 10, urgency: "high", status: "active", expiredAt: new Date(inDays(3)),
      alertCount: 2, lastAlertAt: new Date(),
    }) } as never);

    await expect(sendReminder(appeal(), ["d1"])).rejects.toThrow("can be sent again 12 hours");
    expect(notifyUsers).not.toHaveBeenCalled();
  });
});

describe("editing an appeal", () => {
  const input = (over = {}) => ({ ...editInputOf(appeal()), ...over });

  it("can edit active and expired appeals, only units of fulfilled ones, and not closed ones", () => {
    expect(editMode(appeal(), now)).toBe("full");
    expect(editMode(appeal({ expiredAt: hoursAgo(1) }), now)).toBe("full");
    expect(editMode(appeal({ unitsCollected: 10 }), now)).toBe("units");
    expect(editMode(appeal({ status: "closed" }), now)).toBe("none");
  });

  it("checks units and deadline", () => {
    expect(editError(appeal(), input({ unitsNeeded: 2 }), now)).toMatch("cannot be less than the 3 already donated");
    expect(editError(appeal(), input({ expiredAt: hoursAgo(1) }), now)).toMatch("future");
    expect(editError(appeal(), input({ unitsNeeded: 3 }), now)).toBeNull();
    expect(editError(appeal({ unitsCollected: 10 }), input({ unitsNeeded: 10 }), now)).toMatch("fulfilled");
    expect(editError(appeal({ unitsCollected: 10 }), input({ unitsNeeded: 12 }), now)).toBeNull();
  });

  it("describes what changed", () => {
    expect(describeChanges(appeal(), input())).toEqual([]);
    expect(describeChanges(appeal(), input({ unitsNeeded: 12, urgency: "critical", description: "Bring IC" })))
      .toEqual(["Urgency Urgent → Critical", "Units 10 → 12", "Notes changed"]);
  });

  it("saves a phone and hours with a history line, clears them, and leaves them alone when left out", async () => {
    const had = appeal({ bankPhone: "03-6126 3333" });
    await updateAppeal(had, { ...editInputOf(had), bankPhone: "", hoursEn: "Daily" }, [], "admin1");
    const saved = vi.mocked(updateDoc).mock.calls[0][1] as unknown as Record<string, unknown>;
    expect(saved).toEqual(expect.objectContaining({ bankPhone: null, hoursEn: "Daily", hoursMs: null }));
    expect(describeChanges(had, { ...editInputOf(had), bankPhone: "", hoursEn: "Daily" }))
      .toEqual(["Blood bank phone 03-6126 3333 → (none)", "Donation hours (English) (none) → Daily"]);
    // A log entry from before the fields existed.
    const old = { ...editInputOf(had), unitsNeeded: 12 };
    delete old.bankPhone; delete old.hoursEn; delete old.hoursMs;
    await updateAppeal(had, old, [], "admin1");
    expect(vi.mocked(updateDoc).mock.calls[1][1]).not.toHaveProperty("bankPhone");
  });

  it("tells every pledger about a new place, and only late pledgers about an earlier deadline", () => {
    const pledges = [{ userId: "p1", plannedDate: inDays(1) }, { userId: "p2", plannedDate: inDays(2.5) }];
    const moved = pledgerNotices(appeal(), input({ hospital: "Hospital Sungai Buloh" }), pledges);
    expect(moved).toHaveLength(1);
    expect(moved[0].userIds).toEqual(["p1", "p2"]);
    expect(moved[0].title).toBe("O- appeal: new place to donate");

    const earlier = pledgerNotices(appeal(), input({ expiredAt: inDays(2) }), pledges);
    expect(earlier).toHaveLength(1);
    expect(earlier[0].userIds).toEqual(["p2"]);

    expect(pledgerNotices(appeal(), input({ expiredAt: inDays(5), unitsNeeded: 20 }), pledges)).toEqual([]);
    // Same place in different case is not a move.
    expect(pledgerNotices(appeal(), input({ hospital: "HOSPITAL SELAYANG" }), pledges)).toEqual([]);
  });

  it("saves with a history line and marks a raised urgency", async () => {
    const result = await updateAppeal(appeal(), input({ urgency: "critical", unitsNeeded: 12 }), [], "admin1");

    expect(result).toEqual({ notified: true });
    expect(vi.mocked(updateDoc).mock.calls[0][1]).toEqual(expect.objectContaining({
      urgency: "critical", unitsNeeded: 12, urgencyRaisedAt: "SERVER_TIME",
      editLog: { arrayUnion: [{ at: "NOW", by: "admin1", changes: ["Urgency Urgent → Critical", "Units 10 → 12"] }] },
    }));
    expect(notifyUsers).not.toHaveBeenCalled();
  });

  it("sends the notices worked out on the confirm screen", async () => {
    const notices = pledgerNotices(appeal(), input({ hospital: "Hospital Sungai Buloh" }), [{ userId: "p1", plannedDate: null }]);
    await updateAppeal(appeal(), input({ hospital: "Hospital Sungai Buloh" }), notices, "admin1");

    expect(notifyUsers).toHaveBeenCalledWith(["p1"], expect.objectContaining({ type: "emergency", relatedId: "a1", title: "O- appeal: new place to donate" }));
  });
});
