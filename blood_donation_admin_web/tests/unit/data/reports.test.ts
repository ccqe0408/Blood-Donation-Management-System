import { describe, it, expect, vi } from "vitest";
import { appealsToCsv, deferralsByReason, deferralsToCsv, downloadCsv, eventOutcomes, eventsHeld, eventsToCsv, summarizeDonations, withinRange } from "@/lib/data/reports";
import { deferralFromDoc } from "@/lib/data/deferrals";
import { checkInFromDoc } from "@/lib/data/on-site";
import { donationFromDoc } from "@/lib/data/donations";
import { appealFromDoc } from "@/lib/data/appeals";
import { eventFromDoc } from "@/lib/data/events";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");

const ts = (iso: string) => ({ toDate: () => new Date(iso) });
const donors = new Map([["u1", { fullName: "Ali", bloodNo: "BD-1" }]]);
const donation = (id: string, bloodType: string, volumeMl: number, status?: string) =>
  donationFromDoc(id, { userId: "u1", eventId: "e1", bloodType, volumeMl, donationDate: ts("2026-10-10T02:00:00Z"), ...(status ? { status } : {}) }, donors);

describe("withinRange", () => {
  it("includes both end days and treats an empty bound as open", () => {
    expect(withinRange("2026-10-01T10:00:00.000Z", "2026-10-01", "2026-10-31")).toBe(true);
    expect(withinRange("2026-10-31T10:00:00.000Z", "2026-10-01", "2026-10-31")).toBe(true);
    expect(withinRange("2026-11-01T10:00:00.000Z", "2026-10-01", "2026-10-31")).toBe(false);
    expect(withinRange("2020-01-01T00:00:00.000Z", "", "")).toBe(true);
  });

  it("goes by the Malaysian day: 7 am on 1 Dec in Malaysia is 30 Nov in UTC but counts in December", () => {
    expect(withinRange("2026-11-30T23:00:00.000Z", "2026-12-01", "2026-12-31")).toBe(true);
    expect(withinRange("2026-11-30T23:00:00.000Z", "2026-11-01", "2026-11-30")).toBe(false);
  });
});

describe("summarizeDonations", () => {
  it("counts donations and volume by blood type, leaving out cancelled records", () => {
    const summary = summarizeDonations([donation("d1", "O+", 450), donation("d2", "O+", 400), donation("d3", "A-", 450, "cancelled")]);
    expect(summary).toEqual({
      count: 2, atEvents: 2, forAppeals: 0, wholeBlood: 2, component: 0, totalVolumeMl: 850,
      byBloodType: { "O+": 850 }, countByBloodType: { "O+": 2 },
    });
  });

  it("splits whole blood from component donations", () => {
    const component = donationFromDoc("d5", { userId: "u1", eventId: "e1", bloodType: "A+", volumeMl: 500, donationType: "component", donationDate: ts("2026-10-10T02:00:00Z") }, donors);
    expect(summarizeDonations([donation("d1", "O+", 450), component])).toMatchObject({ wholeBlood: 1, component: 1 });
  });

  it("splits donations at events from those for appeals", () => {
    const forAppeal = donationFromDoc("d4", { userId: "u1", eventId: "", appealId: "ap1", bloodType: "B+", volumeMl: 450, donationDate: ts("2026-10-10T02:00:00Z") }, donors);
    expect(summarizeDonations([donation("d1", "O+", 450), forAppeal])).toMatchObject({ count: 2, atEvents: 1, forAppeals: 1 });
  });
});

describe("eventsToCsv", () => {
  it("adds each event's bookings, donations and volume", () => {
    const event = eventFromDoc("e1", {
      name: "Drive, JB", organizer: "HSA", locationName: "Hall", currentBookings: 5, maxCapacity: 80,
      startTime: ts("2026-10-10T01:00:00Z"), endTime: ts("2026-10-10T05:00:00Z"), status: "upcoming",
    });
    const outcomes = new Map([["e1", { booked: 5, arrived: 4, donated: 1, deferred: 1, waiting: 2, noShows: 2 }]]);
    const csv = eventsToCsv([event], [donation("d1", "O+", 450), donation("d2", "A+", 400, "cancelled")], outcomes, new Date("2026-10-26T00:00:00Z"));
    expect(csv.split("\n")[0]).toBe("Name,Organizer,Location,Start,End,Status,Booked,Capacity,Arrived,Deferred,No-shows,Donations,Volume (ml)");
    expect(csv.split("\n")[1]).toBe('"Drive, JB",HSA,Hall,2026-10-10,2026-10-10,completed,5,80,4,1,2,1,450');
  });
});

describe("eventOutcomes", () => {
  const ended = eventFromDoc("e1", { name: "Drive", startTime: ts("2026-10-10T01:00:00Z"), endTime: ts("2026-10-10T05:00:00Z"), status: "upcoming" });
  const later = eventFromDoc("e2", { name: "Later", startTime: ts("2099-10-10T01:00:00Z"), endTime: ts("2099-10-10T05:00:00Z"), status: "upcoming" });
  const data = {
    bookings: [
      { userId: "u1", eventId: "e1", status: "booked" },
      { userId: "u2", eventId: "e1", status: "booked" },
      { userId: "u3", eventId: "e1", status: "booked" },
      { userId: "u5", eventId: "e1", status: "cancelled" },
      { userId: "u1", eventId: "e2", status: "booked" },
    ],
    checkIns: [checkInFromDoc({ userId: "u4", eventId: "e1", booked: false })],
    records: [donation("d1", "O+", 450), donation("d2", "A+", 450, "cancelled")],
    deferrals: [
      deferralFromDoc("f1", { userId: "u2", eventId: "e1", reason: "low_haemoglobin", status: "active" }),
      deferralFromDoc("f2", { userId: "u3", eventId: "e1", reason: "unwell", status: "cancelled" }),
    ],
  };

  it("counts each event as its page does, with no-shows only once it is over", () => {
    const outcomes = eventOutcomes([ended, later], data, new Date("2026-10-26T00:00:00Z"));
    // u1 donated, u2 was deferred, u4 walked in; u3 never came (their deferral was cancelled as a mistake).
    expect(outcomes.get("e1")).toEqual({ booked: 3, arrived: 3, donated: 1, deferred: 1, waiting: 1, noShows: 1 });
    expect(outcomes.get("e2")).toEqual({ booked: 1, arrived: 0, donated: 0, deferred: 0, waiting: 0, noShows: null });
  });
});

describe("deferralsByReason", () => {
  it("counts deferrals in force by reason, most common first", () => {
    const d = (id: string, reason: string, status = "active") => deferralFromDoc(id, { userId: id, reason, status });
    expect(deferralsByReason([d("1", "unwell"), d("2", "low_haemoglobin"), d("3", "low_haemoglobin"), d("4", "unwell", "cancelled")]))
      .toEqual([["Low haemoglobin", 2], ["Unwell or recent illness", 1]]);
  });
});

describe("appealsToCsv", () => {
  it("lists each appeal with its progress and shown status", () => {
    const appeal = appealFromDoc("a1", {
      bloodType: "O-", hospital: "HSA", urgency: "critical", unitsNeeded: 4, unitsCollected: 1, status: "active",
      createdAt: ts("2026-10-05T00:00:00Z"), expiredAt: ts("2026-10-07T00:00:00Z"),
    });
    const csv = appealsToCsv([appeal], new Map([["a1", "APL-2026-0003"]]), new Date("2026-10-26T00:00:00Z"));
    expect(csv.split("\n")[1]).toBe("APL-2026-0003,2026-10-05,O-,HSA,Critical,4,1,expired,2026-10-07");
  });
});

describe("eventsHeld", () => {
  it("counts only events that are over as held, and those not cancelled still to come as upcoming", () => {
    const now = new Date("2026-12-18T12:00:00+08:00");
    const ev = (id: string, start: string, end: string, status = "upcoming") => eventFromDoc(id, { name: id, startTime: ts(start), endTime: ts(end), status });
    const events = [
      ev("over", "2026-12-01T01:00:00Z", "2026-12-01T05:00:00Z"),
      ev("later", "2026-12-28T01:00:00Z", "2026-12-28T05:00:00Z"),
      ev("off", "2026-12-02T01:00:00Z", "2026-12-02T05:00:00Z", "cancelled"),
    ];
    expect(eventsHeld(events, now)).toEqual({ held: 1, upcoming: 1 });
  });
});

describe("deferralsToCsv", () => {
  it("names the donor, event and admin, and dates by the Malaysian day", () => {
    const d = deferralFromDoc("x1", {
      userId: "u1", eventId: "e1", reason: "low_haemoglobin", recordedBy: "a1", status: "active",
      createdAt: ts("2026-11-30T23:30:00Z"), deferredUntil: ts("2027-01-30T00:00:00Z"), notes: "Hb 11, recheck",
    });
    const csv = deferralsToCsv([d], donors, new Map([["e1", "Drive"]]), new Map([["a1", "Siti"]]));
    expect(csv.split("\n")[0]).toBe("Date,Donor Name,Blood No.,Reason,Deferred Until,Event,Recorded By,Status,Notes");
    expect(csv.split("\n")[1]).toBe('2026-12-01,Ali,BD-1,Low haemoglobin,2027-01-30,Drive,Siti,Active,"Hb 11, recheck"');
  });
});

describe("downloadCsv", () => {
  it("starts the file with a UTF-8 byte order mark so Excel shows Chinese and Malay names correctly", async () => {
    let saved: Blob | undefined;
    URL.createObjectURL = vi.fn((b: Blob) => { saved = b; return "blob:x"; }) as typeof URL.createObjectURL;
    URL.revokeObjectURL = vi.fn();
    vi.spyOn(HTMLAnchorElement.prototype, "click").mockImplementation(() => {});
    downloadCsv("Name\n陈美玲", "x.csv");
    const buffer = await new Promise<ArrayBuffer>((resolve) => {
      const reader = new FileReader();
      reader.onload = () => resolve(reader.result as ArrayBuffer);
      reader.readAsArrayBuffer(saved!);
    });
    const bytes = new Uint8Array(buffer);
    expect([...bytes.slice(0, 3)]).toEqual([0xef, 0xbb, 0xbf]);
  });
});
