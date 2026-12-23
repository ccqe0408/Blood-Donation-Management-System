import { describe, it, expect, vi } from "vitest";
import { overlapsRange, rangeBounds, rangeLabel, rangePreset } from "@/lib/dashboard/date-ranges";
import { eventFromDoc, lowBookings } from "@/lib/data/events";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");

describe("lowBookings", () => {
  const now = new Date("2026-12-14T10:00:00+08:00");
  const event = (hours: number, booked: number, capacity: number | null, status = "upcoming") => eventFromDoc("e", {
    status, currentBookings: booked, maxCapacity: capacity,
    startTime: { toDate: () => new Date(now.getTime() + hours * 3_600_000) },
    endTime: { toDate: () => new Date(now.getTime() + (hours + 6) * 3_600_000) },
  });
  it("flags an event within 3 days with under 30% booked", () => {
    expect(lowBookings(event(48, 14, 50), now)).toBe(true);
    expect(lowBookings(event(48, 15, 50), now)).toBe(false);
    expect(lowBookings(event(80, 0, 50), now)).toBe(false);
    expect(lowBookings(event(-1, 0, 50), now)).toBe(false);
    expect(lowBookings(event(48, 0, null), now)).toBe(false);
    expect(lowBookings(event(48, 0, 50, "cancelled"), now)).toBe(false);
  });
});

describe("date ranges", () => {
  // Wednesday 16 December 2026, 10 am.
  const now = new Date(2026, 11, 16, 10);
  const b = (range: string, from = "", to = "") => rangeBounds({ range, from, to }, now);

  it("works out each preset's first and last day", () => {
    expect(b("")).toBeNull();
    expect(b("today")).toEqual({ from: "2026-12-16", to: "2026-12-16" });
    expect(b("yesterday")).toEqual({ from: "2026-12-15", to: "2026-12-15" });
    expect(b("last7")).toEqual({ from: "2026-12-10", to: "2026-12-16" });
    expect(b("next3")).toEqual({ from: "2026-12-16", to: "2026-12-19" });
    expect(b("week")).toEqual({ from: "2026-12-14", to: "2026-12-20" });
    expect(b("month")).toEqual({ from: "2026-12-01", to: "2026-12-31" });
    expect(b("lastmonth")).toEqual({ from: "2026-11-01", to: "2026-11-30" });
    expect(b("year")).toEqual({ from: "2026-01-01", to: "2026-12-31" });
  });

  it("reads a custom range, and old links with only from and to", () => {
    expect(b("custom", "2026-12-01", "2026-12-05")).toEqual({ from: "2026-12-01", to: "2026-12-05" });
    expect(b("", "2026-12-01", "2026-12-05")).toEqual({ from: "2026-12-01", to: "2026-12-05" });
    expect(b("custom", "2026-12-01")).toEqual({ from: "2026-12-01", to: "9999-12-31" });
    expect(rangePreset({ range: "", from: "", to: "" })).toBe("");
  });

  it("names the range on the filter button", () => {
    expect(rangeLabel({ range: "month", from: "", to: "" })).toBe("This month");
    expect(rangeLabel({ range: "custom", from: "2026-12-01", to: "2026-12-05" })).toMatch(/1 Dec 2026 – 5 Dec 2026/);
    expect(rangeLabel({ range: "custom", from: "2026-12-03", to: "2026-12-03" })).toMatch(/^3 Dec 2026$/);
  });

  it("matches an event running across the range edge", () => {
    const bounds = { from: "2026-12-16", to: "2026-12-16" };
    expect(overlapsRange("2026-12-15T09:00:00", "2026-12-16T09:00:00", bounds)).toBe(true);
    expect(overlapsRange("2026-12-17T09:00:00", "2026-12-17T12:00:00", bounds)).toBe(false);
    expect(overlapsRange("2026-12-17T09:00:00", "2026-12-17T12:00:00", null)).toBe(true);
  });
});
