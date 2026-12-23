import { describe, it, expect, vi } from "vitest";
import { heldBy, identityId, limitBlocks, nextHeld, type DonorEntries } from "@/lib/data/donor-limits";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore", () => ({
  Timestamp: { fromDate: (d: Date) => ({ toDate: () => d }) },
  collection: vi.fn(), doc: vi.fn(), getDocs: vi.fn(), query: vi.fn(), where: vi.fn(), serverTimestamp: vi.fn(), setDoc: vi.fn(),
  runTransaction: vi.fn(), writeBatch: vi.fn(),
}));

const ts = (iso: string) => ({ toDate: () => new Date(iso) });
const JAN = ts("2027-01-10T02:00:00Z"), FEB = ts("2027-02-10T02:00:00Z"), MAR = ts("2027-03-10T02:00:00Z");
const held = (earliest: typeof JAN | null, permanent = false) => ({ earliest, permanent });
const entries = (donations: object[], deferrals: object[] = []): DonorEntries => ({
  donations: new Map(donations.map((d, i) => [`d${i}`, d])), deferrals: new Map(deferrals.map((d, i) => [`f${i}`, d])),
});

describe("identityId", () => {
  it("matches the security rules and both apps", () => {
    expect(identityId({ icPassport: "990101145678" })).toBe("ic_990101145678");
    expect(identityId({ idType: "passport", passportCountry: "Japan", icPassport: "tk123" })).toBe("passport_Japan_TK123");
    expect(identityId({})).toBeNull();
  });
});

describe("heldBy", () => {
  it("takes the latest date of what still counts", () => {
    expect(heldBy(entries([{ nextEligibleDate: JAN }, { nextEligibleDate: MAR, status: "cancelled" }], [{ status: "active", deferredUntil: FEB }]))).toEqual(held(FEB));
    expect(heldBy(entries([], [{ status: "active", deferredUntil: null }]))).toEqual(held(null, true));
    expect(heldBy(entries([], [{ status: "cancelled", deferredUntil: null }]))).toEqual(held(null));
  });

  it("works out the date for an older record without one", () => {
    expect(heldBy(entries([{ donationDate: ts("2026-12-01T02:00:00Z"), donationType: "component" }])).earliest!.toDate().toISOString()).toBe("2026-12-15T02:00:00.000Z");
  });
});

describe("nextHeld", () => {
  it("eases what this account set", () => {
    expect(nextHeld(held(MAR), held(MAR), held(JAN))).toEqual(held(JAN));
    expect(nextHeld(held(null, true), held(null, true), held(null))).toEqual(held(null));
  });

  it("keeps what came from an account that was deleted", () => {
    expect(nextHeld(held(MAR), held(JAN), held(null))).toEqual(held(MAR));
    expect(nextHeld(held(null, true), held(JAN), held(null)).permanent).toBe(true);
  });

  it("takes a later date over a stored one", () => {
    expect(nextHeld(held(JAN), held(null), held(FEB))).toEqual(held(FEB));
    expect(nextHeld(held(null), held(null), held(FEB, true))).toEqual(held(FEB, true));
  });
});

describe("limitBlocks", () => {
  it("is free again on the day it ends", () => {
    const limit = { earliestDate: "2027-01-10T10:00:00+08:00", permanent: false };
    expect(limitBlocks(limit, new Date("2027-01-09T23:00:00+08:00"))).toBe(true);
    expect(limitBlocks(limit, new Date("2027-01-10T08:00:00+08:00"))).toBe(false);
    expect(limitBlocks({ earliestDate: null, permanent: true })).toBe(true);
  });
});
