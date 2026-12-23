import { describe, it, expect } from "vitest";
import { vi } from "vitest";
import { canBeAlerted, deferredDonorIds, papersToCheck, recoveringDonorIds, reasonNotEligible } from "@/lib/data/eligibility";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");

const now = new Date("2026-10-27T10:00:00Z");
const ts = (iso: string) => ({ toDate: () => new Date(iso) });

describe("recoveringDonorIds", () => {
  it("finds donors whose latest counted donation still has them recovering", () => {
    const ids = recoveringDonorIds([
      { userId: "recent", donationDate: ts("2026-10-01T00:00:00Z"), donationType: "whole_blood" },
      { userId: "long-ago", donationDate: ts("2026-06-01T00:00:00Z"), donationType: "whole_blood" },
      { userId: "component", donationDate: ts("2026-10-01T00:00:00Z"), donationType: "component" },
      { userId: "mistake", donationDate: ts("2026-10-20T00:00:00Z"), donationType: "whole_blood", status: "cancelled" },
      { userId: "stored", donationDate: ts("2026-09-01T00:00:00Z"), nextEligibleDate: ts("2026-11-30T00:00:00Z") },
    ], now);
    expect([...ids].sort()).toEqual(["recent", "stored"]);
  });
});

describe("canBeAlerted", () => {
  it("leaves out donors outside 17 to 70 but keeps accounts without a date of birth", () => {
    expect(canBeAlerted({ dateOfBirth: ts("1995-05-01T00:00:00Z") }, now)).toBe(true);
    expect(canBeAlerted({ dateOfBirth: ts("2012-01-01T00:00:00Z") }, now)).toBe(false);
    expect(canBeAlerted({ dateOfBirth: ts("1955-01-01T00:00:00Z") }, now)).toBe(false);
    expect(canBeAlerted({ dateOfBirth: ts("1958-01-01T00:00:00Z") }, now)).toBe(true);
    expect(canBeAlerted({}, now)).toBe(true);
  });

  it("leaves out donors under 45 kg and first-time donors over 60", () => {
    expect(canBeAlerted({ weightKg: 44 }, now)).toBe(false);
    expect(canBeAlerted({ weightKg: 60 }, now)).toBe(true);
    expect(canBeAlerted({ dateOfBirth: ts("1958-01-01T00:00:00Z") }, now, false)).toBe(false);
    expect(canBeAlerted({ dateOfBirth: ts("1995-05-01T00:00:00Z") }, now, false)).toBe(true);
  });
});

describe("papersToCheck", () => {
  it("asks for parental consent at 17 and a medical letter over 60", () => {
    const at = new Date("2026-11-02T04:00:00Z");
    expect(papersToCheck("2009-01-01T00:00:00.000Z", at)).toEqual(["Aged 17: check written consent from a parent or guardian."]);
    expect(papersToCheck("1960-01-01T00:00:00.000Z", at)).toEqual(["Over 60: check this year's medical check-up results or a doctor's letter."]);
    expect(papersToCheck("1990-01-01T00:00:00.000Z", at)).toEqual([]);
    expect(papersToCheck(null, at)).toEqual([]);
  });
});

describe("deferredDonorIds", () => {
  it("finds donors an active deferral still keeps out, including deferrals for good", () => {
    const ids = deferredDonorIds([
      { userId: "low-hb", status: "active", deferredUntil: ts("2026-12-01T00:00:00Z") },
      { userId: "for-good", status: "active", deferredUntil: null },
      { userId: "over", status: "active", deferredUntil: ts("2026-10-01T00:00:00Z") },
      { userId: "mistake", status: "cancelled", deferredUntil: null },
    ], now);
    expect([...ids].sort()).toEqual(["for-good", "low-hb"]);
  });
});

describe("reasonNotEligible", () => {
  const now = new Date("2026-11-02T04:00:00Z");
  const base = { bloodType: "O+", dateOfBirth: "1990-01-01T00:00:00.000Z", records: [], deferrals: [], now };
  const record = (donationDate: string, extra: object = {}) => ({
    status: "active" as const, donationDate, donationType: "whole_blood" as const, nextEligibleDate: null, ...extra,
  });

  it("lets a donor with nothing against them donate", () => {
    expect(reasonNotEligible(base)).toBeNull();
  });

  it("needs a blood type, an age of 17 to 70 and at least 45 kg", () => {
    expect(reasonNotEligible({ ...base, bloodType: "" })).toBe("No blood type on the profile yet.");
    expect(reasonNotEligible({ ...base, dateOfBirth: "2010-06-01T00:00:00.000Z" })).toBe("Under 17 (aged 16).");
    expect(reasonNotEligible({ ...base, dateOfBirth: "1950-01-01T00:00:00.000Z" })).toBe("Over 70 (aged 76).");
    expect(reasonNotEligible({ ...base, weightKg: 44 })).toBe("Weighs 44 kg; donors must weigh at least 45 kg.");
    expect(reasonNotEligible({ ...base, weightKg: 45 })).toBeNull();
  });

  it("lets only a donor who has given before donate past 60", () => {
    const sixtyFive = { ...base, dateOfBirth: "1961-01-01T00:00:00.000Z" };
    expect(reasonNotEligible(sixtyFive))
      .toBe("Aged 65 with no earlier donation on record; first-time donors must be 60 or younger.");
    expect(reasonNotEligible({ ...sixtyFive, records: [record("2025-01-01T02:00:00.000Z", { status: "cancelled" })] })).not.toBeNull();
    expect(reasonNotEligible({ ...sixtyFive, records: [record("2025-01-01T02:00:00.000Z")] })).toBeNull();
  });

  it("reports the deferral keeping the donor out longest", () => {
    const deferrals = [
      { status: "active" as const, deferredUntil: "2026-12-01T00:00:00.000Z", reason: "Low haemoglobin" },
      { status: "active" as const, deferredUntil: "2027-02-01T00:00:00.000Z", reason: "On medication" },
      { status: "cancelled" as const, deferredUntil: null, reason: "Other" },
    ];
    expect(reasonNotEligible({ ...base, deferrals })).toBe("Deferred until 1 Feb 2027: On medication.");
    expect(reasonNotEligible({ ...base, deferrals: [...deferrals, { status: "active", deferredUntil: null, reason: "Other" }] }))
      .toBe("Deferred for good: Other.");
  });

  it("waits out the recovery period of the latest counted donation", () => {
    expect(reasonNotEligible({ ...base, records: [record("2026-10-01T02:00:00.000Z")] }))
      .toBe("Recovering from the last donation; can donate again from 30 Dec 2026.");
    expect(reasonNotEligible({ ...base, records: [record("2026-10-01T02:00:00.000Z", { status: "cancelled" })] })).toBeNull();
    expect(reasonNotEligible({ ...base, records: [record("2026-10-01T02:00:00.000Z", { donationType: "component" })] })).toBeNull();
  });
});
