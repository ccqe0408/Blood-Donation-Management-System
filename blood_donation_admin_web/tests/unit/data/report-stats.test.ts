import { describe, it, expect, vi } from "vitest";
import { ageGroup, appealEfficiency, deferralRates, donationTrend, donorStats, filledAt } from "@/lib/data/report-stats";
import { donationFromDoc } from "@/lib/data/donations";
import { deferralFromDoc } from "@/lib/data/deferrals";
import { appealFromDoc } from "@/lib/data/appeals";
import { myKadBirthDate } from "@/lib/utils/donor-identity";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");

const ts = (iso: string) => ({ toDate: () => new Date(iso) });
const now = new Date("2026-12-18T12:00:00+08:00");
const gift = (id: string, userId: string, day: string, extra: Record<string, unknown> = {}) =>
  donationFromDoc(id, { userId, eventId: "e1", bloodType: "O+", volumeMl: 450, donationDate: ts(`${day}T02:00:00Z`), ...extra }, new Map());

describe("donationTrend", () => {
  it("groups a range of two months or less by week, cut at today", () => {
    const { unit, buckets } = donationTrend([gift("d1", "u1", "2026-12-02"), gift("d2", "u1", "2026-12-09"), gift("d3", "u1", "2026-12-10")], "2026-12-01", "2026-12-31", now);
    expect(unit).toBe("week");
    expect(buckets.map((b) => [b.from, b.to, b.count])).toEqual([
      ["2026-12-01", "2026-12-07", 1],
      ["2026-12-08", "2026-12-14", 2],
      ["2026-12-15", "2026-12-18", 0],
    ]);
  });

  it("groups a longer range by month and leaves cancelled records out", () => {
    const { unit, buckets } = donationTrend(
      [gift("d1", "u1", "2026-03-05"), gift("d2", "u1", "2026-03-20", { status: "cancelled" }), gift("d3", "u1", "2026-05-01")],
      "2026-03-01", "2026-05-31", now,
    );
    expect(unit).toBe("month");
    expect(buckets.map((b) => b.count)).toEqual([1, 0, 1]);
    expect(buckets[0]).toMatchObject({ from: "2026-03-01", to: "2026-03-31" });
  });
});

describe("donorStats", () => {
  const people = [
    { id: "u1", createdAt: "2026-12-03T02:00:00Z", dateOfBirth: "2000-05-01T00:00:00Z", race: "Malay" },
    { id: "u2", createdAt: "2024-01-03T02:00:00Z", dateOfBirth: "1980-05-01T00:00:00Z", race: "Chinese" },
    { id: "u3", createdAt: "2023-01-03T02:00:00Z", dateOfBirth: null, race: "" },
  ];
  const records = [
    gift("d1", "u1", "2026-12-05"),
    gift("d2", "u1", "2026-12-12"),
    gift("d3", "u2", "2026-06-01"),
    gift("d4", "u2", "2026-12-10"),
    gift("d5", "u3", "2025-10-01"),
  ];

  it("counts each donor once, splitting first-time from returning donors", () => {
    const s = donorStats(people, records, "2026-12-01", "2026-12-31", now);
    expect(s).toMatchObject({ newDonors: 1, donors: 2, firstTime: 1, returning: 1, lapsed: 1 });
  });

  it("groups the period's donors by age and race", () => {
    const s = donorStats(people, records, "2026-12-01", "2026-12-31", now);
    expect(s.byAge).toEqual({ "17–24": 0, "25–34": 1, "35–44": 0, "45–59": 1, "60+": 0 });
    expect(s.byRace).toEqual([["Chinese", 1], ["Malay", 1]]);
  });

  it("puts ages in the report's groups", () => {
    expect(ageGroup(17)).toBe("17–24");
    expect(ageGroup(45)).toBe("45–59");
    expect(ageGroup(60)).toBe("60+");
    expect(ageGroup(null)).toBeNull();
  });
});

describe("deferralRates", () => {
  it("gives the share of donors seen who were deferred, overall and per reason", () => {
    const d = (id: string, reason: string, status = "active") => deferralFromDoc(id, { userId: "u", eventId: "e", reason, status, createdAt: ts("2026-12-05T02:00:00Z") });
    const r = deferralRates([d("1", "low_haemoglobin"), d("2", "low_haemoglobin"), d("3", "unwell"), d("4", "unwell", "cancelled")], 17);
    expect(r).toEqual({
      deferred: 3, seen: 20, rate: 15,
      reasons: [{ reason: "Low haemoglobin", count: 2, rate: 10 }, { reason: "Unwell or recent illness", count: 1, rate: 5 }],
    });
  });
});

describe("appeal efficiency", () => {
  const appeal = (id: string, urgency: string, unitsNeeded: number, unitsCollected: number, status = "active", expired = "2027-01-01T00:00:00Z") =>
    appealFromDoc(id, {
      bloodType: "O+", hospital: "H", unitsNeeded, unitsCollected, urgency, status,
      createdAt: ts("2026-12-01T02:00:00Z"), expiredAt: ts(expired),
    });

  it("dates the fill at the donation that made up the last unit asked for", () => {
    const a = appeal("a1", "critical", 2, 2);
    const recs = [gift("d1", "u1", "2026-12-02", { appealId: "a1" }), gift("d2", "u2", "2026-12-04", { appealId: "a1" }), gift("d3", "u3", "2026-12-09", { appealId: "a1" })];
    expect(filledAt(a, recs)).toBe("2026-12-04T02:00:00.000Z");
  });

  it("gives the fulfilled rate over ended appeals and the average days to fill per urgency", () => {
    const appeals = [
      appeal("a1", "critical", 1, 1),
      appeal("a2", "critical", 1, 1),
      appeal("a3", "normal", 5, 1, "active", "2026-12-10T00:00:00Z"),
      appeal("a4", "high", 5, 0),
    ];
    const recs = [gift("d1", "u1", "2026-12-02", { appealId: "a1" }), gift("d2", "u2", "2026-12-04", { appealId: "a2" })];
    const e = appealEfficiency(appeals, recs, now);
    expect(e).toMatchObject({ fulfilled: 2, ended: 3, rate: 67 });
    expect(e.averageDays.find((x) => x.urgency === "critical")).toMatchObject({ days: 2, filled: 2, label: "Critical" });
    expect(e.averageDays.find((x) => x.urgency === "high")?.days).toBeNull();
  });
});

describe("myKadBirthDate", () => {
  it("reads the date of birth at the start of a MyKad number", () => {
    expect(myKadBirthDate("900101145678", now)).toBe("1990-01-01T00:00:00.000Z");
    expect(myKadBirthDate("050630101234", now)).toBe("2005-06-30T00:00:00.000Z");
    expect(myKadBirthDate("901301145678", now)).toBeNull();
    expect(myKadBirthDate("A1234567", now)).toBeNull();
  });
});
