import { describe, it, expect, vi, beforeEach } from "vitest";
import { getDocs, runTransaction } from "firebase/firestore";
import { notifyUsers } from "@/lib/data/notifications";
import {
  appealBloodTypeError, calculateNextEligible, donationNumbers, matchesSource, cancelDonation, changeSummary, diffDonation, donationFromDoc, donationsToCsv,
  recordChangeFromDoc, updateDonation, type DonationRecord,
} from "@/lib/data/donations";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("@/lib/data/notifications", () => ({ notifyUsers: vi.fn(async () => {}) }));
vi.mock("firebase/firestore", () => ({
  collection: vi.fn((_db: unknown, ...path: string[]) => ({ path: path.join("/") })),
  // doc(db, ...path) names a document; doc(collectionRef) is a new one with an automatic id.
  doc: vi.fn((first: { path?: string }, ...path: string[]) => ({ path: path.length ? path.join("/") : `${first.path}/new` })),
  runTransaction: vi.fn(),
  getDocs: vi.fn(async (ref: { path: string }) => ({ docs: ref.path === "donationRecords" ? [{ id: "d1", data: () => stored }] : [] })),
  query: vi.fn((c: unknown) => c),
  where: vi.fn(),
  serverTimestamp: vi.fn(() => "SERVER_TIME"),
  Timestamp: { fromDate: (d: Date) => ({ iso: d.toISOString() }) },
}));

beforeEach(() => vi.clearAllMocks());

const ts = (iso: string) => ({ toDate: () => new Date(iso) });
const stored = {
  userId: "u1", eventId: "e1", bloodType: "O+", volumeMl: 450, donationDate: ts("2026-10-01T02:00:00.000Z"),
  location: "Hall", eventName: "Campus Drive", donationType: "whole_blood", recordedBy: "a1", notes: null,
};
const donors = new Map([["u1", { fullName: "Ali", bloodNo: "BD-0A1B2C" }]]);
const who = { reason: "Checked against the bag label", adminId: "a2" };

/** Runs the next transaction against [docs] (path → data) and returns the writes it made, in order. */
function withStored(docs: Record<string, Record<string, unknown>>) {
  const writes: [string, string, unknown][] = [];
  vi.mocked(runTransaction).mockImplementationOnce(async (_db, fn) => fn({
    get: async (ref: { path: string }) => ({ exists: () => ref.path in docs, data: () => docs[ref.path] }),
    update: (ref: { path: string }, data: unknown) => { writes.push(["update", ref.path, data]); },
    set: (ref: { path: string }, data: unknown) => { writes.push(["set", ref.path, data]); },
  } as never));
  return writes;
}

describe("donationFromDoc", () => {
  it("joins the donor's name and blood number", () => {
    const r = donationFromDoc("d1", stored, donors);
    expect(r).toMatchObject({ donorName: "Ali", bloodNo: "BD-0A1B2C", status: "active", donationDate: "2026-10-01T02:00:00.000Z" });
  });

  it("still shows a record whose donor document was deleted", () => {
    const r = donationFromDoc("d1", { ...stored, userId: "gone" }, donors);
    expect(r.donorName).toBe("Unknown donor");
    expect(r.bloodNo).toBe("—");
  });

  it("keeps a cancelled record marked as cancelled, with why", () => {
    const r = donationFromDoc("d1", { ...stored, status: "cancelled", cancelReason: "Wrong donor" }, donors);
    expect(r).toMatchObject({ status: "cancelled", cancelReason: "Wrong donor" });
  });

  it("reads an eligibility warning staff recorded the donation despite", () => {
    const r = donationFromDoc("d1", { ...stored, eligibilityIssue: "Deferred until 1 Dec 2026", overrideReason: "Doctor cleared" }, donors);
    expect(r).toMatchObject({ eligibilityIssue: "Deferred until 1 Dec 2026", overrideReason: "Doctor cleared" });
    expect(donationFromDoc("d1", stored, donors).eligibilityIssue).toBeNull();
  });
});

describe("calculateNextEligible", () => {
  it("waits 14 days after a component donation and 90 after whole blood", () => {
    const day = new Date("2026-10-01T00:00:00.000Z");
    expect(calculateNextEligible(day, "component").toISOString()).toBe("2026-10-15T00:00:00.000Z");
    expect(calculateNextEligible(day, "whole_blood").toISOString()).toBe("2026-12-30T00:00:00.000Z");
  });
});

describe("record history", () => {
  const before = { bloodType: "A+", volumeMl: 350, donationType: "whole_blood" as const, notes: null };

  it("lists only the fields that changed, treating empty and missing notes alike", () => {
    expect(diffDonation(before, { ...before, notes: "  " })).toEqual({});
    expect(diffDonation(before, { ...before, bloodType: "B+", volumeMl: 450 })).toEqual({
      bloodType: { from: "A+", to: "B+" }, volumeMl: { from: 350, to: 450 },
    });
  });

  it("describes a change as the admin app does", () => {
    expect(changeSummary({ bloodType: { from: "A+", to: "B+" }, volumeMl: { from: 350, to: 450 }, notes: { from: null, to: "Lab" } }))
      .toBe("Blood type A+ → B+; Volume 350 ml → 450 ml; Notes (none) → Lab");
  });

  it("labels a donation moved to another event in the admin app", () => {
    expect(changeSummary({ eventName: { from: "Campus Drive", to: "City Drive" } })).toBe("Event Campus Drive → City Drive");
  });

  it("reads an entry written by either app", () => {
    const data = { action: "edited", by: "a1", at: ts("2026-11-03T01:00:00.000Z"), reason: "Lab", changes: { volumeMl: { from: 350, to: 450 } } };
    expect(recordChangeFromDoc("h1", data)).toEqual({
      id: "h1", action: "edited", by: "a1", at: "2026-11-03T01:00:00.000Z", reason: "Lab", changes: { volumeMl: { from: 350, to: 450 } },
    });
  });
});

describe("updateDonation", () => {
  it("saves the correction and its history entry together, then tells the donor", async () => {
    const record: DonationRecord = donationFromDoc("d1", stored, donors);
    const writes = withStored({ "donationRecords/d1": { ...stored } });

    await updateDonation(record, { bloodType: "O-", volumeMl: 400, donationType: "component", notes: "Corrected" }, who);

    expect(writes).toEqual([
      ["update", "donationRecords/d1", {
        bloodType: "O-", volumeMl: 400, donationType: "component", notes: "Corrected",
        nextEligibleDate: { iso: "2026-10-15T02:00:00.000Z" }, updatedBy: "a2", updatedAt: "SERVER_TIME",
      }],
      ["set", "donationRecords/d1/history/new", {
        action: "edited", by: "a2", at: "SERVER_TIME", reason: "Checked against the bag label",
        changes: {
          bloodType: { from: "O+", to: "O-" }, volumeMl: { from: 450, to: 400 },
          donationType: { from: "whole_blood", to: "component" }, notes: { from: null, to: "Corrected" },
        },
      }],
    ]);
    expect(notifyUsers).toHaveBeenCalledWith(["u1"], expect.objectContaining({
      type: "donation_updated", relatedId: "d1",
      body: "Your donation on 1 Oct 2026 at Campus Drive was corrected: Blood type O+ → O-; Volume 450 ml → 400 ml; Donation type Whole blood → Component. Reason: Checked against the bag label",
      bodyMs: "Derma anda pada 1 Oct 2026 di Campus Drive telah dibetulkan: Jenis darah O+ → O-; Isipadu 450 ml → 400 ml; Jenis derma Darah penuh → Komponen. Sebab: Checked against the bag label",
    }));
  });

  it("does not tell the donor when only the staff notes change", async () => {
    const record = donationFromDoc("d1", stored, donors);
    const writes = withStored({ "donationRecords/d1": { ...stored } });
    await updateDonation(record, { bloodType: "O+", volumeMl: 450, donationType: "whole_blood", notes: "Bag 2" }, who);
    expect(writes).toHaveLength(2);
    expect(notifyUsers).not.toHaveBeenCalled();
  });

  it("needs a reason and a real change", async () => {
    const record = donationFromDoc("d1", stored, donors);
    const same = { bloodType: "O+", volumeMl: 450, donationType: "whole_blood" as const, notes: "" };
    await expect(updateDonation(record, { ...same, volumeMl: 400 }, { ...who, reason: " " })).rejects.toThrow("Say why");
    await expect(updateDonation(record, same, who)).rejects.toThrow("Nothing was changed.");
    expect(runTransaction).not.toHaveBeenCalled();
  });

  it("refuses to change a record cancelled meanwhile", async () => {
    const writes = withStored({ "donationRecords/d1": { ...stored, status: "cancelled" } });
    const change = { bloodType: "O-", volumeMl: 450, donationType: "whole_blood" as const, notes: null };
    await expect(updateDonation(donationFromDoc("d1", stored, donors), change, who)).rejects.toThrow("cancelled");
    expect(writes).toEqual([]);
  });
});

describe("donations for appeals", () => {
  const appeal = { bloodType: "B+", compatibleBloodTypes: ["B+", "B-", "O+", "O-"] };
  const forAppeal = () => donationFromDoc("d2", { ...stored, eventId: "", eventName: "Hospital Sultanah Aminah", appealId: "ap1", bloodType: "B+" }, donors);

  it("reads which appeal a donation counts towards", () => {
    expect(forAppeal().appealId).toBe("ap1");
    expect(donationFromDoc("d1", stored, donors).appealId).toBeNull();
  });

  it("allows only a blood type the appeal can use", () => {
    expect(appealBloodTypeError(forAppeal(), "O-", appeal)).toBeNull();
    expect(appealBloodTypeError(forAppeal(), "A+", appeal)).toBe("This donation counts towards a B+ appeal, which can only use B+, B-, O+, O-.");
  });

  it("refuses to save a correction the appeal cannot use", async () => {
    const writes = withStored({ "donationRecords/d2": { ...stored, appealId: "ap1" }, "emergencyAppeals/ap1": appeal });

    await expect(updateDonation(forAppeal(), { bloodType: "A+", volumeMl: 450, donationType: "whole_blood", notes: null }, who))
      .rejects.toThrow("B+ appeal");
    expect(writes).toEqual([]);
  });
});

describe("cancelDonation", () => {
  it("marks the record cancelled with why and by whom, adds it to the history and tells the donor", async () => {
    const writes = withStored({ "donationRecords/d1": { ...stored } });
    await cancelDonation({ id: "d1", userId: "u1" }, who);
    expect(writes).toEqual([
      ["update", "donationRecords/d1", { status: "cancelled", cancelReason: "Checked against the bag label", cancelledBy: "a2", cancelledAt: "SERVER_TIME" }],
      ["set", "donationRecords/d1/history/new", { action: "cancelled", by: "a2", at: "SERVER_TIME", reason: "Checked against the bag label" }],
    ]);
    expect(notifyUsers).toHaveBeenCalledWith(["u1"], expect.objectContaining({
      type: "donation_cancelled", relatedId: "d1",
      body: "Your donation record for 1 Oct 2026 at Campus Drive was cancelled and no longer counts as a donation. Reason: Checked against the bag label",
    }));
  });

  it("gives the appeal its unit back in the same transaction", async () => {
    const writes = withStored({
      "donationRecords/d2": { ...stored, appealId: "ap1" },
      "emergencyAppeals/ap1": { unitsCollected: 3 },
    });
    await cancelDonation({ id: "d2", userId: "u1" }, who);
    expect(writes[2]).toEqual(["update", "emergencyAppeals/ap1", { unitsCollected: 2 }]);
  });

  it("leaves the appeal alone when the lab result had already taken the donation off it", async () => {
    const writes = withStored({
      "donationRecords/d2": { ...stored, appealId: "ap1", countsTowardAppeal: false },
      "emergencyAppeals/ap1": { unitsCollected: 3 },
    });
    await cancelDonation({ id: "d2", userId: "u1" }, who);
    expect(writes.map(([, path]) => path)).toEqual(["donationRecords/d2", "donationRecords/d2/history/new"]);
  });

  it("frees the donor's IC in the same transaction, as this was the donation that held it", async () => {
    const held = { ...stored, nextEligibleDate: ts("2026-12-30T02:00:00.000Z") };
    vi.mocked(getDocs).mockResolvedValueOnce({ docs: [{ id: "d1", data: () => held }] } as never);
    const writes = withStored({
      "donationRecords/d1": held,
      "users/u1": { icPassport: "990101145678" },
      "donorLimits/ic_990101145678": { earliestDate: ts("2026-12-30T02:00:00.000Z"), permanent: false, deactivated: false },
    });
    await cancelDonation({ id: "d1", userId: "u1" }, who);
    expect(writes[2]).toEqual(["set", "donorLimits/ic_990101145678", {
      earliestDate: null, permanent: false, deactivated: false, updatedAt: "SERVER_TIME", updatedBy: "a2",
    }]);
  });

  it("needs a reason, and does nothing to a record already cancelled", async () => {
    await expect(cancelDonation({ id: "d1", userId: "u1" }, { ...who, reason: "" })).rejects.toThrow("Say why");
    const writes = withStored({ "donationRecords/d1": { ...stored, status: "cancelled" } });
    await cancelDonation({ id: "d1", userId: "u1" }, who);
    expect(writes).toEqual([]);
    expect(notifyUsers).not.toHaveBeenCalled();
  });
});

describe("donationsToCsv", () => {
  it("quotes values containing commas and names the admin who recorded it", () => {
    const record = donationFromDoc("d1", { ...stored, eventName: "Drive, JB" }, donors);
    const csv = donationsToCsv([record], new Map([["a1", "Siti"]]));
    expect(csv.split("\n")[1]).toBe(',2026-10-01,Ali,BD-0A1B2C,O+,450,whole_blood,"Drive, JB",Hall,Siti,Recorded,');
  });

  it("names the appeal a donation counts towards", () => {
    const record = donationFromDoc("d2", { ...stored, appealId: "ap1" }, donors);
    const csv = donationsToCsv([record], new Map(), new Map([["ap1", "B+ appeal · HSA"]]));
    expect(csv.split("\n")[1].endsWith(",Recorded,B+ appeal · HSA")).toBe(true);
  });
});

describe("matchesSource and donationNumbers", () => {
  const typeOf = (id: string) => (id === "ap1" ? "emergency" : "low_inventory");
  const atEvent = { eventId: "e1", appealId: null };
  const forAppeal = { eventId: "", appealId: "ap1" };

  it("matches whole groups, appeal types and single events or appeals", () => {
    expect(matchesSource(atEvent, [], typeOf)).toBe(true);
    expect(matchesSource(atEvent, ["events"], typeOf)).toBe(true);
    expect(matchesSource(forAppeal, ["events"], typeOf)).toBe(false);
    expect(matchesSource(forAppeal, ["type:emergency"], typeOf)).toBe(true);
    expect(matchesSource(forAppeal, ["type:low_inventory"], typeOf)).toBe(false);
    expect(matchesSource(atEvent, ["e:e2", "e:e1"], typeOf)).toBe(true);
    expect(matchesSource(forAppeal, ["a:ap1"], typeOf)).toBe(true);
  });

  it("numbers records per year in the order they were entered", () => {
    const n = donationNumbers([
      { id: "b", createdAt: "2026-03-01T00:00:00Z", donationDate: "2026-03-01T00:00:00Z" },
      { id: "a", createdAt: undefined, donationDate: "2026-01-01T00:00:00Z" },
      { id: "c", createdAt: "2027-01-02T00:00:00Z", donationDate: "2027-01-02T00:00:00Z" },
    ]);
    expect([n.get("a"), n.get("b"), n.get("c")]).toEqual(["DON-2026-0001", "DON-2026-0002", "DON-2027-0001"]);
  });
});
