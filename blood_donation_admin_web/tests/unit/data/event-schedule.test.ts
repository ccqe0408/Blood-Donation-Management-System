import { describe, expect, it } from "vitest";
import {
  defaultSchedule, describeSchedule, malaysiaDayBounds, scheduleError, scheduleFromIso, scheduleToIso,
} from "@/lib/data/event-schedule";

const now = new Date("2026-11-01T12:00:00+08:00"); // 1 Nov 2026, 12:00 in Malaysia

describe("event schedule", () => {
  it("defaults a new event to tomorrow in Malaysia, 09:00 to 17:00", () => {
    expect(defaultSchedule(now)).toEqual({ date: "2026-11-02", start: "09:00", end: "17:00" });
    // 23:30 UTC on 31 Oct is already 1 Nov in Malaysia.
    expect(defaultSchedule(new Date("2026-10-31T23:30:00Z")).date).toBe("2026-11-02");
  });

  it("reads the times as Malaysia time, whatever the computer's time zone", () => {
    const { startTime, endTime } = scheduleToIso({ date: "2026-11-02", start: "09:30", end: "16:00" });
    expect(startTime).toBe("2026-11-02T01:30:00.000Z");
    expect(endTime).toBe("2026-11-02T08:00:00.000Z");
  });

  it("reads a stored event back into the form", () => {
    const s = { date: "2026-11-05", start: "10:00", end: "18:15" };
    const { startTime, endTime } = scheduleToIso(s);
    expect(scheduleFromIso(startTime, endTime)).toEqual(s);
  });

  it("gives the Malaysia day an event falls on", () => {
    const { dayStart, dayEnd } = malaysiaDayBounds("2026-11-02T01:30:00.000Z");
    expect(dayStart.toISOString()).toBe("2026-11-01T16:00:00.000Z");
    expect(dayEnd.toISOString()).toBe("2026-11-02T16:00:00.000Z");
  });

  it("rejects an end time that is not after the start", () => {
    expect(scheduleError({ date: "2026-11-02", start: "14:00", end: "14:00" }, now)).toMatch(/later than start/);
    expect(scheduleError({ date: "2026-11-02", start: "14:00", end: "09:00" }, now)).toMatch(/later than start/);
  });

  it("rejects an event that starts in the past", () => {
    expect(scheduleError({ date: "2026-11-01", start: "09:00", end: "17:00" }, now)).toMatch(/future/);
    expect(scheduleError({ date: "2026-11-01", start: "13:00", end: "17:00" }, now)).toBeNull();
  });

  it("lets an edit keep a start time that has already passed", () => {
    const s = { date: "2026-11-01", start: "09:00", end: "17:00" };
    const { startTime } = scheduleToIso(s);
    expect(scheduleError({ ...s, end: "18:00" }, now, startTime)).toBeNull();
    expect(scheduleError({ ...s, start: "10:00" }, now, startTime)).toMatch(/future/);
  });

  it("asks for every part when one is missing", () => {
    expect(scheduleError({ date: "", start: "09:00", end: "17:00" }, now)).toMatch(/date, start time and end time/);
  });

  it("describes the chosen day and length unambiguously", () => {
    expect(describeSchedule({ date: "2026-11-07", start: "09:00", end: "17:00" })).toBe("Sat, 7 Nov 2026 · 9:00 am – 5:00 pm (8 h, Malaysia time)");
    expect(describeSchedule({ date: "2026-11-07", start: "09:00", end: "11:30" })).toBe("Sat, 7 Nov 2026 · 9:00 am – 11:30 am (2 h 30 min, Malaysia time)");
    expect(describeSchedule({ date: "2026-11-07", start: "11:00", end: "09:00" })).toBeNull();
  });
});
