import { describe, it, expect } from "vitest";
import { countsTowardTotals } from "@/lib/dashboard/donation-records";

describe("countsTowardTotals", () => {
  it("counts a recorded donation", () => {
    expect(countsTowardTotals({ status: "active", volumeMl: 450 })).toBe(true);
  });

  it("counts a record from before cancelling existed", () => {
    expect(countsTowardTotals({ volumeMl: 450 })).toBe(true);
  });

  it("does not count a cancelled record", () => {
    expect(countsTowardTotals({ status: "cancelled", volumeMl: 450 })).toBe(false);
  });
});
