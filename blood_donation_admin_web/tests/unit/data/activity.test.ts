import { describe, it, expect, vi, beforeEach } from "vitest";
import { setDoc } from "firebase/firestore";
import { changeLines, filterActivity, targetHref } from "@/lib/data/activity";
import { recordActivity, type AuditEntry } from "@/lib/data/audit-log";

const auth = vi.hoisted(() => ({ currentUser: null as null | { uid: string } }));
vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: auth, firebaseApp: {} }));
vi.mock("firebase/firestore", () => ({
  collection: vi.fn(() => ({})),
  doc: vi.fn(() => ({ id: "new" })),
  serverTimestamp: vi.fn(() => "NOW"),
  setDoc: vi.fn(async () => {}),
}));

const entry = (over: Partial<AuditEntry>): AuditEntry => ({
  id: "x", actorId: "a1", action: "appeal.edit", targetType: "appeal", targetId: "ap1", targetLabel: "O+ appeal · HKL",
  before: null, after: null, reason: null, at: "2026-12-10T02:00:00.000Z", ...over,
});

describe("activity log", () => {
  it("says what changed, field by field", () => {
    expect(changeLines(entry({ before: { urgency: "normal", units: 5 }, after: { urgency: "urgent", units: 5 } }))).toEqual(["urgency: normal → urgent"]);
    expect(changeLines(entry({ after: { rows: 120 } }))).toEqual(["rows: 120"]);
  });

  it("shows a logged time in Malaysia time, not UTC", () => {
    expect(changeLines(entry({ after: { expiredAt: "2026-12-29T09:00:00.000Z" } }))).toEqual(["expiredAt: 2026-12-29 17:00"]);
    expect(changeLines(entry({ after: { expiredAt: "2026-12-31T20:30:00.000Z" } }))).toEqual(["expiredAt: 2027-01-01 04:30"]);
    expect(changeLines(entry({ after: { startsAt: "2026-12-23T09:00" } }))).toEqual(["startsAt: 2026-12-23 09:00"]);
  });

  it("filters by person, action group, record and date", () => {
    const rows = [
      entry({ id: "1", actorId: "a1", action: "appeal.close", at: "2026-12-01T02:00:00.000Z" }),
      entry({ id: "2", actorId: "a2", action: "event.cancel", targetId: "e1", at: "2026-12-15T02:00:00.000Z" }),
      entry({ id: "3", actorId: "a1", action: "appeal.edit", at: "2026-12-16T02:00:00.000Z" }),
    ];
    const f = { actor: "", action: "", target: "", bounds: null };
    expect(filterActivity(rows, f).map((e) => e.id)).toEqual(["3", "2", "1"]);
    expect(filterActivity(rows, { ...f, actor: "a1" }).map((e) => e.id)).toEqual(["3", "1"]);
    expect(filterActivity(rows, { ...f, action: "event." }).map((e) => e.id)).toEqual(["2"]);
    expect(filterActivity(rows, { ...f, target: "e1" }).map((e) => e.id)).toEqual(["2"]);
    expect(filterActivity(rows, { ...f, bounds: { from: "2026-12-10", to: "2026-12-15" } }).map((e) => e.id)).toEqual(["2"]);
  });

  it("links each entry to what it was about", () => {
    expect(targetHref({ targetType: "donor", targetId: "u1" })).toBe("/donors/view?id=u1");
    expect(targetHref({ targetType: "donation", targetId: "r1" })).toBe("/donations?record=r1");
    expect(targetHref({ targetType: "export", targetId: "x.csv" })).toBeNull();
  });
});

describe("recordActivity", () => {
  beforeEach(() => vi.mocked(setDoc).mockClear());

  it("writes an entry in the signed-in admin's name", async () => {
    auth.currentUser = { uid: "a1" };
    await recordActivity({ action: "data.export", targetType: "export", targetId: "f.csv", targetLabel: "f.csv", after: { rows: 3 } });
    expect(setDoc).toHaveBeenCalledWith({ id: "new" }, expect.objectContaining({ actorId: "a1", action: "data.export", at: "NOW", after: { rows: 3 } }));
  });

  it("does nothing when no one is signed in, and never throws", async () => {
    auth.currentUser = null;
    await recordActivity({ action: "data.export", targetType: "export", targetId: "f.csv", targetLabel: "f.csv" });
    expect(setDoc).not.toHaveBeenCalled();
    auth.currentUser = { uid: "a1" };
    vi.mocked(setDoc).mockRejectedValueOnce(new Error("denied"));
    await expect(recordActivity({ action: "data.export", targetType: "export", targetId: "f.csv", targetLabel: "f.csv" })).resolves.toBeUndefined();
  });
});
