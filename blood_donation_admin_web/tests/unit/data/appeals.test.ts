import { describe, it, expect, vi, beforeEach } from "vitest";
import { getDoc, getDocs, updateDoc, where } from "firebase/firestore";
import { notifyUsers } from "@/lib/data/notifications";
import {
  needsAttention,
  appealFromDoc, appealNumbers, closeAppeal, compatibleDonorTypes, createAppeals, displayStatus, planAppealAlerts, suggestedUrgency, distanceKm, parseUnits,
} from "@/lib/data/appeals";

const { batchSet, ids } = vi.hoisted(() => ({ batchSet: vi.fn(), ids: { n: 0 } }));

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("@/lib/data/notifications", () => ({ notifyUsers: vi.fn(async () => {}) }));
// Changes are saved with their log entry; here they show as the plain write.
vi.mock("@/lib/data/audit-log", async (orig) => (await import("../helpers/plain-logged-writes")).withPlainLoggedWrites(await orig<object>()));
vi.mock("firebase/firestore", () => ({
  setDoc: vi.fn(async () => {}),
  GeoPoint: class { constructor(public latitude: number, public longitude: number) {} },
  collection: vi.fn((_db: unknown, ...path: string[]) => ({ path: path.join("/") })),
  doc: vi.fn((_db: unknown, ...path: string[]) => (path.length ? { path: path.join("/") } : { id: `appeal${++ids.n}` })),
  writeBatch: vi.fn(() => ({ set: batchSet, commit: vi.fn(async () => {}) })),
  query: vi.fn((col: unknown) => col),
  where: vi.fn((field: string, op: string, value: unknown) => ({ field, op, value })),
  getDoc: vi.fn(),
  getDocs: vi.fn(async () => ({ docs: [] })),
  Timestamp: { fromDate: (d: Date) => d },
  updateDoc: vi.fn(async () => {}),
  // A transaction that reads and writes through the same mocks.
  runTransaction: vi.fn(async (_db: unknown, fn: (tx: unknown) => unknown) => {
    const firestore = await import("firebase/firestore");
    return fn({ get: firestore.getDoc, update: firestore.updateDoc });
  }),
  serverTimestamp: vi.fn(() => "SERVER_TIME"),
}));

const HKL = { lat: 3.1717, lng: 101.7005 };
const donor = (id: string, data: Record<string, unknown>) => ({ id, data: () => data });

beforeEach(() => { vi.clearAllMocks(); ids.n = 0; });

describe("compatibleDonorTypes", () => {
  it("lists the donor types whose red cells a patient can receive", () => {
    expect(compatibleDonorTypes("O-")).toEqual(["O-"]);
    expect(compatibleDonorTypes("AB+")).toHaveLength(8);
    expect(compatibleDonorTypes("B+")).toEqual(["B+", "B-", "O+", "O-"]);
  });
});

describe("displayStatus", () => {
  const base = { bloodType: "O-", unitsNeeded: 4, status: "active" };
  const now = new Date("2026-11-01T00:00:00Z");
  const later = new Date("2026-11-03T00:00:00Z");

  it("is active while units are still needed before the deadline", () => {
    expect(displayStatus(appealFromDoc("a", { ...base, unitsCollected: 3, expiredAt: later }), now)).toBe("active");
  });
  it("is fulfilled once every unit is donated, even after the deadline", () => {
    expect(displayStatus(appealFromDoc("a", { ...base, unitsCollected: 4, expiredAt: new Date("2026-10-01") }), now)).toBe("fulfilled");
  });
  it("is expired after the deadline", () => {
    expect(displayStatus(appealFromDoc("a", { ...base, unitsCollected: 1, expiredAt: new Date("2026-10-31") }), now)).toBe("expired");
  });
  it("is closed when an admin closed it", () => {
    expect(displayStatus(appealFromDoc("a", { ...base, status: "closed", unitsCollected: 4, expiredAt: later }), now)).toBe("closed");
  });
});

describe("appealFromDoc pledge count", () => {
  it("reads how many donors pledged, as the user app keeps it", () => {
    expect(appealFromDoc("a", { pledgeCount: 3 }).pledgeCount).toBe(3);
  });
  it("is 0 for appeals from before the count existed, and never negative", () => {
    expect(appealFromDoc("a", {}).pledgeCount).toBe(0);
    expect(appealFromDoc("a", { pledgeCount: -1 }).pledgeCount).toBe(0);
  });
});

describe("parseUnits", () => {
  it("accepts whole numbers from 1 to 500 only", () => {
    expect(parseUnits("6")).toBe(6);
    expect(parseUnits("0")).toBeNull();
    expect(parseUnits("2.5")).toBeNull();
    expect(parseUnits("")).toBeNull();
    expect(parseUnits("501")).toBeNull();
  });
});

describe("distanceKm", () => {
  it("measures Kuala Lumpur to Johor Bahru at about 300 km", () => {
    const km = distanceKm(HKL, { lat: 1.4583, lng: 103.747 });
    expect(km).toBeGreaterThan(280);
    expect(km).toBeLessThan(320);
  });
});

describe("planAppealAlerts", () => {
  it("alerts compatible donors nearby or with no location, but not far, recovering or too old ones", async () => {
    vi.mocked(getDocs)
      .mockResolvedValueOnce({
        docs: [
          donor("near", { bloodType: "O-", location: { latitude: 3.14, longitude: 101.69 } }),
          donor("unknown-place", { bloodType: "O-" }),
          donor("in-johor", { bloodType: "O-", location: { latitude: 1.4583, longitude: 103.747 } }),
          donor("recovering", { bloodType: "O-" }),
          donor("too-old", { bloodType: "O-", dateOfBirth: new Date("1950-01-01") }),
          donor("deferred-before", { bloodType: "O-", icPassport: "990101145678" }),
        ],
      } as never)
      .mockResolvedValueOnce({
        docs: [{ data: () => ({ userId: "recovering", donationDate: new Date(), donationType: "whole_blood" }) }],
      } as never)
      .mockResolvedValueOnce({ docs: [] } as never) // deferrals
      .mockResolvedValueOnce({ docs: [] } as never) // the over-60 donor's history
      // Deferred for good under an account since deleted.
      .mockResolvedValueOnce({ docs: [{ id: "ic_990101145678", data: () => ({ permanent: true }) }] } as never);

    const plan = await planAppealAlerts(["O-"], HKL);

    expect(where).toHaveBeenCalledWith("bloodType", "in", ["O-"]);
    expect([...plan.keys()]).toEqual(["near", "unknown-place"]);
  });

  it("alerts a donor over 60 only if they have given before", async () => {
    vi.mocked(getDocs)
      .mockResolvedValueOnce({
        docs: [
          donor("first-timer", { bloodType: "O-", dateOfBirth: new Date("1961-01-01") }),
          donor("regular", { bloodType: "O-", dateOfBirth: new Date("1961-01-01") }),
        ],
      } as never)
      .mockResolvedValueOnce({ docs: [] } as never) // recent donations
      .mockResolvedValueOnce({ docs: [] } as never) // deferrals
      // Each over-60 donor's history, in turn: none for the first-timer.
      .mockResolvedValueOnce({ docs: [] } as never)
      .mockResolvedValueOnce({ docs: [{ data: () => ({ userId: "regular", status: "active" }) }] } as never);

    const plan = await planAppealAlerts(["O-"], HKL);

    expect(where).toHaveBeenCalledWith("userId", "==", "first-timer");
    expect([...plan.keys()]).toEqual(["regular"]);
  });

  it("lists for each donor only the requested types they can give", async () => {
    vi.mocked(getDocs).mockResolvedValueOnce({
      docs: [donor("o-neg", { bloodType: "O-" }), donor("a-pos", { bloodType: "A+" }), donor("b-neg", { bloodType: "B-" })],
    } as never);

    const plan = await planAppealAlerts(["A+", "B+", "O-"], HKL);

    expect(where).toHaveBeenCalledWith("bloodType", "in", ["A+", "A-", "O+", "O-", "B+", "B-"]);
    expect(plan.get("o-neg")).toEqual(["A+", "B+", "O-"]);
    expect(plan.get("a-pos")).toEqual(["A+"]);
    expect(plan.get("b-neg")).toEqual(["B+"]);
  });
});

describe("createAppeals", () => {
  const draft = {
    hospital: "Hospital Kuala Lumpur", hospitalAddress: "Jalan Pahang", location: HKL,
    urgency: "critical" as const, appealType: "emergency" as const, description: "", expiredAt: "2026-11-05T12:00:00.000Z",
    lines: [{ bloodType: "O-", unitsNeeded: 6 }],
  };

  it("stores the appeal with no units yet and the donor types that can give", async () => {
    const ids = await createAppeals(draft, new Map(), "admin1");

    expect(ids).toEqual(["appeal1"]);
    expect(batchSet.mock.calls[0][1]).toEqual(expect.objectContaining({
      bloodType: "O-", compatibleBloodTypes: ["O-"], unitsNeeded: 6, unitsCollected: 0, pledgeCount: 0,
      urgency: "critical", appealType: "emergency", status: "active", createdBy: "admin1", ownerId: "admin1", description: null,
    }));
    expect(notifyUsers).not.toHaveBeenCalled();
  });

  it("stores one appeal per blood type and sends each donor one alert for the types they can give", async () => {
    const multi = { ...draft, appealType: "low_inventory" as const, lines: [{ bloodType: "A+", unitsNeeded: 5 }, { bloodType: "O-", unitsNeeded: 3 }] };
    const plan = new Map([["o1", ["A+", "O-"]], ["o2", ["A+", "O-"]], ["a1", ["A+"]]]);

    const ids = await createAppeals(multi, plan, "admin1");

    expect(ids).toEqual(["appeal1", "appeal2"]);
    expect(batchSet).toHaveBeenCalledTimes(2);
    expect(notifyUsers).toHaveBeenCalledTimes(2);
    expect(notifyUsers).toHaveBeenCalledWith(["o1", "o2"], expect.objectContaining({
      title: "Critical: A+ and O- Blood Needed",
      body: "Hospital Kuala Lumpur is running low on A+ and O- blood. Your blood type can help.",
      titleMs: "Kritikal: Darah A+ dan O- Diperlukan",
      relatedId: "appeal1", priority: "high",
    }));
    expect(notifyUsers).toHaveBeenCalledWith(["a1"], expect.objectContaining({
      title: "Critical: A+ Blood Needed",
      body: "Hospital Kuala Lumpur is running low on A+ blood and needs 5 donors. Your blood type can help.",
      relatedId: "appeal1", targetBloodTypes: ["A+", "A-", "O+", "O-"],
    }));
  });

  it("titles urgent appeals Urgent and normal ones with no prefix", async () => {
    const plan = new Map([["d", ["O-"]]]);
    await createAppeals({ ...draft, urgency: "high" }, plan, "admin1");
    await createAppeals({ ...draft, urgency: "normal" }, plan, "admin1");

    expect(notifyUsers).toHaveBeenCalledWith(["d"], expect.objectContaining({ title: "Urgent: O- Blood Needed", titleMs: "Segera: Darah O- Diperlukan" }));
    expect(notifyUsers).toHaveBeenCalledWith(["d"], expect.objectContaining({ title: "O- Blood Needed", priority: "normal" }));
  });
});

describe("appealNumbers", () => {
  it("numbers appeals per year in the order they were created", () => {
    const numbers = appealNumbers([
      { id: "c", createdAt: "2026-03-01T00:00:00.000Z" },
      { id: "a", createdAt: "2025-12-30T00:00:00.000Z" },
      { id: "b", createdAt: "2026-01-05T00:00:00.000Z" },
    ]);
    expect(numbers.get("a")).toBe("APL-2025-0001");
    expect(numbers.get("b")).toBe("APL-2026-0001");
    expect(numbers.get("c")).toBe("APL-2026-0002");
  });
});

describe("suggestedUrgency", () => {
  it("is critical for emergencies and for stock at the Low level, urgent otherwise", () => {
    expect(suggestedUrgency("emergency")).toBe("critical");
    expect(suggestedUrgency("low_inventory", "low")).toBe("critical");
    expect(suggestedUrgency("low_inventory", "medium")).toBe("high");
    expect(suggestedUrgency("low_inventory")).toBe("high");
  });
});

describe("appealFromDoc appeal type", () => {
  it("treats appeals saved before the field existed as emergencies", () => {
    expect(appealFromDoc("a", { bloodType: "O-" }).appealType).toBe("emergency");
    expect(appealFromDoc("b", { bloodType: "O-", appealType: "low_inventory" }).appealType).toBe("low_inventory");
  });
});

describe("closeAppeal", () => {
  const appeal = appealFromDoc("a1", { bloodType: "O-", hospital: "HKL", unitsNeeded: 4, status: "active", expiredAt: new Date() });

  it("closes the appeal and tells the donors who pledged", async () => {
    vi.mocked(getDoc).mockResolvedValueOnce({ exists: () => true, data: () => ({ status: "active" }) } as never);
    vi.mocked(getDocs).mockResolvedValueOnce({ docs: [{ id: "donorB" }, { id: "donorC" }] } as never);

    await closeAppeal(appeal, "admin1");

    expect(vi.mocked(updateDoc).mock.calls[0][1]).toEqual({ status: "closed", closedAt: "SERVER_TIME", closedBy: "admin1" });
    expect(notifyUsers).toHaveBeenCalledWith(["donorB", "donorC"], expect.objectContaining({ type: "emergency_closed", relatedId: "a1" }));
  });

  it("refuses an appeal another admin already closed", async () => {
    vi.mocked(getDoc).mockResolvedValueOnce({ exists: () => true, data: () => ({ status: "closed" }) } as never);

    await expect(closeAppeal(appeal, "admin2")).rejects.toThrow("This appeal is already closed.");
    expect(notifyUsers).not.toHaveBeenCalled();
  });
});

describe("needsAttention", () => {
  const now = new Date("2026-12-14T10:00:00+08:00");
  const at = (days: number) => new Date(now.getTime() + days * 86_400_000).toISOString();
  const base = {
    id: "a", bloodType: "O-", compatibleBloodTypes: ["O-"], hospital: "H", hospitalAddress: "", location: null,
    unitsNeeded: 10, unitsCollected: 0, pledgeCount: 0, urgency: "normal" as const, appealType: "emergency" as const,
    description: null, expiredAt: at(2), status: "active" as const, createdBy: "x", ownerId: "x", createdAt: at(-5), closedAt: null, alertCount: 1, lastAlertAt: "2026-12-01T00:00:00.000Z", urgencyRaisedAt: null, edits: [],
  };

  it("flags an active appeal due within 3 days with under half donated", () => {
    expect(needsAttention(base, now)).toBe(true);
    expect(needsAttention({ ...base, unitsCollected: 5 }, now)).toBe(false);
    expect(needsAttention({ ...base, expiredAt: at(4) }, now)).toBe(false);
    expect(needsAttention({ ...base, expiredAt: at(-1) }, now)).toBe(false);
    expect(needsAttention({ ...base, status: "closed" }, now)).toBe(false);
  });
});
