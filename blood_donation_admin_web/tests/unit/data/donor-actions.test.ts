import { describe, it, expect, vi, beforeEach } from "vitest";
import { getDoc, getDocs, increment, runTransaction, writeBatch } from "firebase/firestore";
import { notifyUsers } from "@/lib/data/notifications";
import { applyLabBloodTypes, labKind, labMessage, phoneLinks, setDonorActive } from "@/lib/data/donor-actions";
import { donorEligibility, canBeAlerted } from "@/lib/data/eligibility";
import { pendingLabResults, searchPending } from "@/lib/data/lab-results";
import { donorFromDoc } from "@/lib/data/donors";
import { donationFromDoc } from "@/lib/data/donations";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("@/lib/data/notifications", () => ({ notifyUsers: vi.fn(async () => {}) }));
vi.mock("firebase/firestore", () => ({
  collection: vi.fn((_db: unknown, ...path: string[]) => ({ path: path.join("/") })),
  doc: vi.fn((parent: { path?: string } | unknown, ...path: string[]) => ({
    path: path.length ? [...((parent as { path?: string }).path ? [(parent as { path: string }).path] : []), ...path].join("/") : `${(parent as { path: string }).path}/new`,
  })),
  getDoc: vi.fn(),
  getDocs: vi.fn(),
  increment: vi.fn((n: number) => ({ increment: n })),
  query: vi.fn((c: unknown) => c),
  where: vi.fn(),
  serverTimestamp: vi.fn(() => "NOW"),
  writeBatch: vi.fn(),
  runTransaction: vi.fn(),
}));

const ts = (iso: string) => ({ toDate: () => new Date(iso) });

let batch: { update: ReturnType<typeof vi.fn>; set: ReturnType<typeof vi.fn>; commit: ReturnType<typeof vi.fn> };
beforeEach(() => {
  batch = { update: vi.fn(), set: vi.fn(), commit: vi.fn(async () => {}) };
  vi.mocked(writeBatch).mockReturnValue(batch as never);
  vi.mocked(notifyUsers).mockClear();
});

describe("lab blood type messages", () => {
  it("confirms a type the donor entered, or says what the lab found instead", () => {
    expect(labMessage("confirm", "A+", "A+").body).toBe("The blood bank has confirmed your blood type: A+.");
    expect(labMessage("confirm", "A+", "O+").body).toBe("The blood bank's lab test shows your blood type is A+, not O+ as entered in your profile. Your profile has been updated.");
  });

  it("says plainly that a correction is a correction, and apologises", () => {
    const m = labMessage("correct", "B+", "A+");
    expect(m.body).toBe("Correction: the blood type we told you before was wrong. Your blood type is B+. We are sorry for the confusion.");
    expect(m.bodyMs).toContain("Pembetulan");
  });

  it("treats a donor not yet confirmed as a first result, and a confirmed one as a correction", () => {
    expect(labKind({ id: "u", fullName: "A", bloodType: "O+", bloodTypeConfirmed: false, selfReportedBloodType: null })).toBe("confirm");
    expect(labKind({ id: "u", fullName: "A", bloodType: "O+", bloodTypeConfirmed: true, selfReportedBloodType: "O+" })).toBe("correct");
  });
});

describe("applyLabBloodTypes", () => {
  const donor = { id: "u1", fullName: "Ali", bloodType: "O+", bloodTypeConfirmed: false, selfReportedBloodType: null };

  it("updates the profile and records, takes a unit off an appeal that cannot use the new type, logs it and tells the donor", async () => {
    vi.mocked(getDocs).mockResolvedValue({ docs: [
      { id: "r1", ref: { path: "donationRecords/r1" }, data: () => ({ status: "active", bloodType: "O+", appealId: "ap1" }) },
      { id: "r2", ref: { path: "donationRecords/r2" }, data: () => ({ status: "cancelled", bloodType: "O+" }) },
    ] } as never);
    vi.mocked(getDoc).mockResolvedValue({ exists: () => true, data: () => ({ bloodType: "O-", compatibleBloodTypes: ["O-"] }) } as never);

    await applyLabBloodTypes([{ donor, bloodType: "A+", kind: "confirm" }], { adminId: "a1", reason: "Lab report" });

    expect(batch.update).toHaveBeenCalledWith({ path: "users/u1" }, expect.objectContaining({
      bloodType: "A+", bloodTypeConfirmed: true, bloodTypeConfirmedBy: "a1", selfReportedBloodType: "O+",
    }));
    expect(batch.update).toHaveBeenCalledWith({ path: "donationRecords/r1" }, expect.objectContaining({ bloodType: "A+", countsTowardAppeal: false }));
    expect(batch.update).toHaveBeenCalledWith({ path: "emergencyAppeals/ap1" }, { unitsCollected: increment(-1) });
    // The cancelled record is left as it was.
    expect(batch.update).not.toHaveBeenCalledWith({ path: "donationRecords/r2" }, expect.anything());
    expect(batch.set).toHaveBeenCalledWith(expect.anything(), expect.objectContaining({ action: "donor.blood_type_confirm", actorId: "a1", targetId: "u1", reason: "Lab report" }));
    expect(batch.commit).toHaveBeenCalled();
    expect(notifyUsers).toHaveBeenCalledWith(["u1"], expect.objectContaining({ title: "Blood Type Confirmed" }));
  });

  it("undoing goes back to what the donor entered and logs the withdrawal", async () => {
    vi.mocked(getDocs).mockResolvedValue({ docs: [] } as never);
    await applyLabBloodTypes(
      [{ donor: { ...donor, bloodType: "A+", bloodTypeConfirmed: true, selfReportedBloodType: "O+" }, bloodType: "O+", kind: "undo" }],
      { adminId: "a1", reason: "Wrong report" },
    );
    expect(batch.update).toHaveBeenCalledWith({ path: "users/u1" }, expect.objectContaining({ bloodType: "O+", bloodTypeConfirmed: false, selfReportedBloodType: "O+" }));
    expect(batch.set).toHaveBeenCalledWith(expect.anything(), expect.objectContaining({ action: "donor.blood_type_undo" }));
  });
});

describe("setDonorActive", () => {
  it("deactivates with the reason, holds it against the IC, logs it and tells the donor why notices stop", async () => {
    vi.mocked(getDocs).mockResolvedValue({ docs: [] } as never);
    const stored: Record<string, object> = { "users/u1": { icPassport: "990101145678" } };
    vi.mocked(runTransaction).mockImplementationOnce(async (_db, fn) => fn({
      get: async (ref: { path: string }) => ({ exists: () => ref.path in stored, data: () => stored[ref.path] }),
      update: batch.update, set: batch.set,
    } as never));
    await setDonorActive({ id: "u1", fullName: "Ali", accountStatus: "active" }, false, { adminId: "a1", reason: "Duplicate account" });
    expect(batch.update).toHaveBeenCalledWith({ path: "users/u1" }, expect.objectContaining({ accountStatus: "deactivated", deactivatedBy: "a1", deactivationReason: "Duplicate account" }));
    expect(batch.set).toHaveBeenCalledWith(expect.anything(), expect.objectContaining({ action: "donor.deactivate", reason: "Duplicate account" }));
    expect(batch.set).toHaveBeenCalledWith({ path: "donorLimits/ic_990101145678" }, { earliestDate: null, permanent: false, deactivated: true, updatedAt: "NOW", updatedBy: "a1" });
    expect(notifyUsers).toHaveBeenCalledWith(["u1"], expect.objectContaining({ title: "Account Deactivated" }));
  });

  it("refuses without a reason", async () => {
    await expect(setDonorActive({ id: "u1", fullName: "Ali", accountStatus: "active" }, false, { adminId: "a1", reason: " " })).rejects.toThrow("Say why");
  });
});

describe("phoneLinks", () => {
  it("turns Malaysian numbers into call and WhatsApp links", () => {
    expect(phoneLinks("+60 12-345 6789")).toEqual({ tel: "tel:+60123456789", whatsapp: "https://wa.me/60123456789" });
    expect(phoneLinks("0123456789")).toEqual({ tel: "tel:+60123456789", whatsapp: "https://wa.me/60123456789" });
    expect(phoneLinks("123")).toBeNull();
  });
});

describe("donorEligibility", () => {
  const now = new Date("2026-12-18T12:00:00+08:00");
  const base = { bloodType: "O+", dateOfBirth: "1990-01-01T00:00:00Z", weightKg: 60, records: [], deferrals: [], now };

  it("is green when the donor can give, orange while recovering, red when deferred", () => {
    expect(donorEligibility(base)).toMatchObject({ status: "can", label: "Can donate" });
    expect(donorEligibility({ ...base, records: [{ status: "active", donationDate: "2026-12-01T02:00:00Z", donationType: "whole_blood", nextEligibleDate: null }] }))
      .toMatchObject({ status: "recovering", label: "Recovering until 1 Mar 2027" });
    expect(donorEligibility({ ...base, deferrals: [{ status: "active", deferredUntil: "2027-01-15T00:00:00Z", reason: "Low haemoglobin" }] }))
      .toMatchObject({ status: "deferred", label: "Deferred · Low haemoglobin" });
  });

  it("keeps out a person whose earlier account was deferred or switched off", () => {
    const limit = { earliestDate: "2027-02-01T00:00:00Z", permanent: false, deactivated: false };
    expect(donorEligibility({ ...base, limit })).toMatchObject({ status: "deferred", detail: "Deferred until 1 Feb 2027: kept on file for this IC or passport." });
    expect(donorEligibility({ ...base, limit: { ...limit, earliestDate: "2026-12-01T00:00:00Z" } }).status).toBe("can");
    expect(donorEligibility({ ...base, limit: { ...limit, deactivated: true } }).status).toBe("deactivated");
  });

  it("puts a deactivated account first", () => {
    expect(donorEligibility({ ...base, deactivated: true }).status).toBe("deactivated");
  });

  it("sends no appeal alerts to a deactivated account", () => {
    expect(canBeAlerted({ accountStatus: "deactivated" }, now)).toBe(false);
    expect(canBeAlerted({}, now)).toBe(true);
  });
});

describe("pendingLabResults", () => {
  it("lists donors who have given blood but are not lab confirmed, by where they first gave", () => {
    const donors = [
      donorFromDoc("u1", { fullName: "Ali", bloodType: "O+" }),
      donorFromDoc("u2", { fullName: "Bee", bloodType: "A+", bloodTypeConfirmed: true }),
      donorFromDoc("u3", { fullName: "Chan", bloodType: "B+" }),
      donorFromDoc("u4", { fullName: "Dev", bloodType: "AB+", accountStatus: "deactivated" }),
      donorFromDoc("u5", { fullName: "Eve", bloodType: "O-" }),
    ];
    const rec = (id: string, userId: string, eventId: string, day: string, extra = {}) =>
      donationFromDoc(id, { userId, eventId, eventName: `Drive ${eventId}`, bloodType: "O+", volumeMl: 450, donationDate: ts(`${day}T02:00:00Z`), ...extra }, new Map());
    const groups = pendingLabResults(donors, [
      rec("r1", "u1", "e1", "2026-12-12"),
      rec("r2", "u2", "e1", "2026-12-12"),
      rec("r3", "u3", "e2", "2026-12-01"),
      rec("r4", "u3", "e1", "2026-12-12"),
      rec("r5", "u4", "e1", "2026-12-12"),
      rec("r6", "u5", "e1", "2026-12-12", { status: "cancelled" }),
    ]);
    expect(groups.map((g) => [g.label, g.rows.map((r) => r.donor.fullName)])).toEqual([
      ["Drive e1 · 12 Dec 2026", ["Ali"]],
      ["Drive e2 · 1 Dec 2026", ["Chan"]],
    ]);
  });

  it("finds a waiting donor by any of their blood bags, typed or scanned", () => {
    const donors = [donorFromDoc("u1", { fullName: "Ali", bloodNo: "BD-1A2B3C" }), donorFromDoc("u2", { fullName: "Bee", bloodNo: "BD-FFFFFF" })];
    const rec = (id: string, userId: string, day: string, bagNo?: string) =>
      donationFromDoc(id, { userId, eventId: "e1", eventName: "Drive", bloodType: "O+", volumeMl: 450, donationDate: ts(`${day}T02:00:00Z`), bagNo }, new Map());
    const groups = pendingLabResults(donors, [rec("r1", "u1", "2026-09-01", "W12345"), rec("r2", "u1", "2026-12-12", "W67890"), rec("r3", "u2", "2026-12-12")]);
    const found = (q: string) => searchPending(groups, q, new Map([["r3", "DON-2026-0003"]])).flatMap((g) => g.rows.map((r) => r.donor.fullName));
    expect(found("w67-890")).toEqual(["Ali"]);
    expect(found("W12345")).toEqual(["Ali"]);
    expect(found("DON-2026-0003")).toEqual(["Bee"]);
    expect(found("bee")).toEqual(["Bee"]);
    expect(found("W99999")).toEqual([]);
    expect(found(" ")).toHaveLength(2);
  });

  it("shows the newest bag with its own donation, not with an earlier one", () => {
    const rec = (id: string, eventName: string, day: string, extra = {}) =>
      donationFromDoc(id, { userId: "u1", eventId: id, eventName, bloodType: "O+", volumeMl: 450, donationDate: ts(`${day}T02:00:00Z`), ...extra }, new Map());
    const groups = pendingLabResults([donorFromDoc("u1", { fullName: "Ali" })], [
      rec("r1", "June Drive", "2026-06-03"),
      rec("r3", "December Drive", "2026-12-20", { bagNo: "W3" }),
      rec("r2", "September Drive", "2026-09-10", { bagNo: "W2" }),
      rec("r4", "Wrong donor", "2026-12-21", { bagNo: "W4", status: "cancelled" }),
    ]);
    expect(groups.map((g) => [g.label, g.rows.map((r) => [r.record.bagNo, r.otherBags.map((d) => d.bagNo)])])).toEqual([
      ["December Drive · 20 Dec 2026", [["W3", ["W2"]]]],
    ]);
  });
});
