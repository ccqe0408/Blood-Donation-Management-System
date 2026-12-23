import { describe, it, expect, vi } from "vitest";
import { calculateAge, donationSummary, donorFromDoc } from "@/lib/data/donors";
import { donationFromDoc } from "@/lib/data/donations";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");

const ts = (iso: string) => ({ toDate: () => new Date(iso) });
const donors = new Map([["u1", { fullName: "Ali", bloodNo: "BD-0A1B2C" }]]);
const record = (id: string, date: string, volumeMl: number, status?: string) =>
  donationFromDoc(id, { userId: "u1", volumeMl, donationDate: ts(date), ...(status ? { status } : {}) }, donors);

describe("donationSummary", () => {
  it("totals and dates only donations that count, leaving out a cancelled one", () => {
    const summary = donationSummary([
      record("d1", "2026-06-01T00:00:00.000Z", 450),
      record("d2", "2026-10-20T00:00:00.000Z", 450, "cancelled"),
      record("d3", "2026-03-01T00:00:00.000Z", 400),
    ]);
    expect(summary.totalVolumeMl).toBe(850);
    expect(summary.lastDonation?.id).toBe("d1");
  });

  it("has no last donation for a donor who has none", () => {
    expect(donationSummary([])).toEqual({ totalVolumeMl: 0, lastDonation: null });
  });
});

describe("calculateAge", () => {
  it("is unknown without a date of birth", () => {
    expect(calculateAge(null)).toBeNull();
  });
  it("counts full years", () => {
    expect(calculateAge("2000-12-31T00:00:00.000Z", new Date("2026-10-26T00:00:00.000Z"))).toBe(25);
  });
});

describe("donorFromDoc", () => {
  it("leaves a missing date of birth as null", () => {
    expect(donorFromDoc("u1", { fullName: "Ali" }).dateOfBirth).toBeNull();
  });
});
