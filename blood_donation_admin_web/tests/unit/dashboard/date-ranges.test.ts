import { describe, it, expect } from "vitest";
import {
  dateKey, overlapsRange, startOfToday, startOfThisMonth, eventDayCounts, previousPeriod, rangeBounds, rangeIsBackwards, rangeQuery,
} from "@/lib/dashboard/date-ranges";

describe("date-ranges", () => {
  const fixed = new Date(2026, 6, 15, 14, 30, 0); // 15 Jul 2026, 14:30

  it("startOfToday zeroes the time but keeps the date", () => {
    expect(startOfToday(fixed)).toEqual(new Date(2026, 6, 15, 0, 0, 0, 0));
  });

  it("startOfThisMonth resets to day 1 at midnight", () => {
    expect(startOfThisMonth(fixed)).toEqual(new Date(2026, 6, 1, 0, 0, 0, 0));
  });

  it("defaults to the current time when no argument is given", () => {
    const before = startOfToday();
    expect(before.getHours()).toBe(0);
    expect(before.getMinutes()).toBe(0);
  });
});

describe("eventDayCounts", () => {
  const now = new Date(2026, 10, 2, 10);
  const at = (day: number, hour: number) => new Date(2026, 10, day, hour);

  it("counts events running today apart from later ones, and leaves cancelled ones out", () => {
    const counts = eventDayCounts(
      [
        { start: at(2, 9), end: at(2, 17), cancelled: false },
        { start: at(2, 7), end: at(2, 9), cancelled: false }, // ended this morning: still today's
        { start: at(2, 18), end: at(2, 22), cancelled: false },
        { start: at(3, 9), end: at(3, 17), cancelled: false },
        { start: at(20, 9), end: at(20, 17), cancelled: false },
        { start: at(2, 9), end: at(2, 17), cancelled: true },
      ],
      now,
    );
    expect(counts).toEqual({ today: 3, upcoming: 2 });
  });
});

describe("dateKey and overlapsRange", () => {
  it("gives the local calendar day, not the UTC one", () => {
    const sevenAm = new Date(2026, 11, 14, 7, 0);
    expect(dateKey(sevenAm)).toBe("2026-12-14");
  });
  it("tells whether an event runs on a day", () => {
    const start = new Date(2026, 11, 14, 9).toISOString();
    const end = new Date(2026, 11, 14, 17).toISOString();
    expect(overlapsRange(start, end, { from: "2026-12-14", to: "2026-12-14" })).toBe(true);
    expect(overlapsRange(start, end, { from: "2026-12-15", to: "2026-12-15" })).toBe(false);
  });
});

describe("report periods", () => {
  const now = new Date("2026-12-18T10:00:00+08:00");
  const v = (range: string, from = "", to = "") => ({ range, from, to });

  it("reads the Malaysian day of an instant", () => {
    expect(dateKey("2026-11-30T23:30:00Z")).toBe("2026-12-01");
    expect(dateKey("2026-12-01T15:59:00Z")).toBe("2026-12-01");
  });

  it("covers this quarter and last year", () => {
    expect(rangeBounds(v("quarter"), now)).toEqual({ from: "2026-10-01", to: "2026-12-31" });
    expect(rangeBounds(v("lastyear"), now)).toEqual({ from: "2025-01-01", to: "2025-12-31" });
  });

  it("compares this month so far with the same days of last month", () => {
    expect(previousPeriod(v("month"), now)).toEqual({ from: "2026-11-01", to: "2026-11-18", against: "same days last month" });
  });

  it("compares last month with the whole month before", () => {
    expect(previousPeriod(v("lastmonth"), now)).toEqual({ from: "2026-10-01", to: "2026-10-31", against: "the month before" });
  });

  it("compares last year with the year before", () => {
    expect(previousPeriod(v("lastyear"), now)).toEqual({ from: "2024-01-01", to: "2024-12-31", against: "the year before" });
  });

  it("steps a custom range back by its own length", () => {
    expect(previousPeriod(v("custom", "2026-12-08", "2026-12-14"), now)).toEqual({ from: "2026-12-01", to: "2026-12-07", against: "previous 7 days" });
  });

  it("has nothing to compare all time or a backwards range with", () => {
    expect(previousPeriod(v(""), now)).toBeNull();
    expect(rangeIsBackwards(v("custom", "2026-12-10", "2026-12-01"))).toBe(true);
    expect(previousPeriod(v("custom", "2026-12-10", "2026-12-01"), now)).toBeNull();
  });

  it("turns a range into a link query for another page", () => {
    expect(rangeQuery({ from: "2026-12-01", to: "2026-12-31" })).toBe("range=custom&from=2026-12-01&to=2026-12-31");
    expect(rangeQuery(null)).toBe("");
  });
});
