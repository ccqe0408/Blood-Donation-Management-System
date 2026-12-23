import { describe, it, expect } from "vitest";
import { countTrend, percentTrend, samePeriodLastMonth } from "@/lib/dashboard/comparisons";

describe("samePeriodLastMonth", () => {
  it("runs from the 1st of last month to the same day and time", () => {
    const { start, end } = samePeriodLastMonth(new Date(2026, 11, 14, 10, 30));
    expect(start).toEqual(new Date(2026, 10, 1));
    expect(end).toEqual(new Date(2026, 10, 14, 10, 30));
  });

  it("stops at the end of a shorter month", () => {
    expect(samePeriodLastMonth(new Date(2026, 2, 31, 9)).end).toEqual(new Date(2026, 1, 28, 9));
  });
});

describe("trends", () => {
  it("compares counts", () => {
    expect(countTrend(5, 2, "yesterday")).toEqual({ text: "+3 vs yesterday", direction: "up" });
    expect(countTrend(1, 3, "yesterday")).toEqual({ text: "−2 vs yesterday", direction: "down" });
    expect(countTrend(2, 2, "yesterday")).toEqual({ text: "Same as yesterday", direction: "flat" });
  });

  it("compares as a percentage", () => {
    expect(percentTrend(11200, 10000, "this time last month")).toEqual({ text: "+12% vs this time last month", direction: "up" });
    expect(percentTrend(9000, 10000, "this time last month").direction).toBe("down");
    expect(percentTrend(500, 0, "this time last month").text).toBe("None this time last month");
  });
});
