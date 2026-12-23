import { describe, it, expect } from "vitest";
import { chartScale, dailyCounts, trendStart, trendSummary } from "@/lib/dashboard/donation-trend";

const now = new Date(2026, 10, 26, 15, 0);

describe("trendStart", () => {
  it("starts 13 days before today so 14 days are shown", () => {
    expect(trendStart(now)).toEqual(new Date(2026, 10, 13));
  });
});

describe("dailyCounts", () => {
  it("keeps every day, oldest first, with empty days at 0", () => {
    const days = dailyCounts([new Date(2026, 10, 26, 9), new Date(2026, 10, 26, 11), new Date(2026, 10, 20, 10)], now);
    expect(days).toHaveLength(14);
    expect(days[0].day).toEqual(new Date(2026, 10, 13));
    expect(days[13]).toEqual({ day: new Date(2026, 10, 26), count: 2 });
    expect(days[7]).toEqual({ day: new Date(2026, 10, 20), count: 1 });
    expect(days.reduce((s, d) => s + d.count, 0)).toBe(3);
  });

  it("ignores donations before the window", () => {
    expect(dailyCounts([new Date(2026, 10, 12, 23)], now).every((d) => d.count === 0)).toBe(true);
  });

  it("crosses a month boundary", () => {
    const days = dailyCounts([new Date(2026, 11, 1, 8)], new Date(2026, 11, 3));
    expect(days[0].day).toEqual(new Date(2026, 10, 20));
    expect(days[11].count).toBe(1);
  });
});

describe("chartScale", () => {
  it("uses round, evenly spaced gridlines with at most four steps", () => {
    expect(chartScale(0)).toEqual({ max: 4, step: 1 });
    expect(chartScale(3)).toEqual({ max: 3, step: 1 });
    expect(chartScale(5)).toEqual({ max: 6, step: 2 });
    expect(chartScale(12)).toEqual({ max: 15, step: 5 });
    expect(chartScale(38)).toEqual({ max: 40, step: 10 });
    expect(chartScale(430)).toEqual({ max: 600, step: 200 });
  });
});

describe("trendSummary", () => {
  it("totals the period and gives the average per day to one decimal", () => {
    const days = [3, 0, 5, 1].map((count, i) => ({ day: new Date(2026, 11, i + 1), count }));
    expect(trendSummary(days)).toEqual({ total: 9, perDay: 2.3 });
    expect(trendSummary([])).toEqual({ total: 0, perDay: 0 });
  });
});
