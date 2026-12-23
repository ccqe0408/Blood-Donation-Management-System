import { describe, it, expect, vi, beforeEach } from "vitest";
import { runTransaction } from "firebase/firestore";
import { advanceReport, correctedSince, isOverdue, reportFromDoc, reportMessage, reportOwner } from "@/lib/data/donation-reports";
import { notifyUsers } from "@/lib/data/notifications";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("@/lib/data/notifications", () => ({ notifyUsers: vi.fn(async () => {}) }));
vi.mock("firebase/firestore", () => ({
  collection: vi.fn((_db: unknown, path: string) => ({ path })),
  doc: vi.fn((first: { path?: string }, ...path: string[]) => (path.length ? { path: path.join("/"), id: path.at(-1) } : { path: `${first.path}/new`, id: "log1" })),
  query: vi.fn(), where: vi.fn(),
  runTransaction: vi.fn(),
  serverTimestamp: vi.fn(() => "SERVER_TIME"),
  Timestamp: { fromDate: (d: Date) => ({ iso: d.toISOString() }) },
}));
beforeEach(() => vi.clearAllMocks());

const ts = (iso: string) => ({ toDate: () => new Date(iso) });
const now = new Date("2026-12-19T04:00:00Z");
const record = { id: "d1", userId: "u1", donorName: "Ali", eventName: "Campus Drive", donationDate: "2026-12-01T02:00:00.000Z" };
const first = { kind: "submitted", text: "Wrong volume", at: ts("2026-12-17T02:00:00Z") };
const report = { userId: "u1", message: "Wrong volume", status: "submitted", submittedAt: ts("2026-12-17T02:00:00Z"), dueAt: ts("2026-12-22T15:59:59Z"), log: [first] };

type Write = [string, Record<string, unknown>];
function withStored(docs: Record<string, Record<string, unknown>>): Write[] {
  const writes: Write[] = [];
  const save = (ref: { path: string }, data: Record<string, unknown>) => { writes.push([ref.path, data]); };
  vi.mocked(runTransaction).mockImplementationOnce(async (_db, fn) => fn({
    get: async (ref: { path: string }) => ({ exists: () => ref.path in docs, data: () => docs[ref.path] }), update: save, set: save,
  } as never));
  return writes;
}

describe("advanceReport", () => {
  it("starts on a report with its log entry, without telling the donor", async () => {
    const writes = withStored({ "donationReports/d1": report });
    await advanceReport(record, { kind: "processing" }, "a1", now);
    expect(writes[0]).toEqual(["donationReports/d1", {
      status: "processing", handledBy: "a1", handledAt: "SERVER_TIME", logId: "log1",
      log: [first, { kind: "processing", text: "", at: { iso: now.toISOString() } }],
    }]);
    expect(writes[1][1]).toMatchObject({ action: "report.start", targetId: "d1", actorId: "a1", at: "SERVER_TIME" });
    expect(notifyUsers).not.toHaveBeenCalled();
  });

  it("gives a new reply date, the end of that day in Malaysia, and tells the donor why", async () => {
    const writes = withStored({ "donationReports/d1": { ...report, status: "more_time" } });
    await advanceReport(record, { kind: "more_time", reason: " Lab is rechecking ", day: "2026-12-24" }, "a1", now);
    expect(writes[0][1]).toMatchObject({ status: "more_time", delayReason: "Lab is rechecking", dueAt: { iso: "2026-12-24T15:59:59.000Z" } });
    expect(notifyUsers).toHaveBeenCalledWith(["u1"], expect.objectContaining({
      type: "donation_report", relatedId: "d1",
      body: "We are still checking your donation on 1 Dec 2026 at Campus Drive. We expect to reply by 24 Dec 2026. Reason: Lab is rechecking",
    }));
  });

  it("needs a reason, a date ahead and a reply", async () => {
    await expect(advanceReport(record, { kind: "more_time", reason: " ", day: "2026-12-24" }, "a1", now)).rejects.toThrow("Say why");
    await expect(advanceReport(record, { kind: "more_time", reason: "x", day: "2026-12-18" }, "a1", now)).rejects.toThrow("still ahead");
    await expect(advanceReport(record, { kind: "resolved", outcome: "confirmed", reply: " " }, "a1", now)).rejects.toThrow("Write a reply");
    expect(runTransaction).not.toHaveBeenCalled();
  });

  it("says Corrected only when the record was changed after the report", async () => {
    const step = { kind: "resolved", outcome: "corrected", reply: "Now 450 ml." } as const;
    let writes = withStored({ "donationReports/d1": report, "donationRecords/d1": { updatedAt: ts("2026-12-10T00:00:00Z") } });
    await expect(advanceReport(record, step, "a1", now)).rejects.toThrow("has not been changed");
    expect(writes).toEqual([]);
    expect(notifyUsers).not.toHaveBeenCalled();

    writes = withStored({ "donationReports/d1": report, "donationRecords/d1": { updatedAt: ts("2026-12-18T00:00:00Z") } });
    await advanceReport(record, step, "a1", now);
    expect(writes[0][1]).toMatchObject({ status: "resolved", outcome: "corrected", reply: "Now 450 ml.", resolvedAt: "SERVER_TIME" });
    expect(notifyUsers).toHaveBeenCalledWith(["u1"], expect.objectContaining({ title: "Reply to Your Report" }));
  });

  it("refuses a second answer", async () => {
    withStored({ "donationReports/d1": { ...report, status: "resolved" } });
    await expect(advanceReport(record, { kind: "resolved", outcome: "confirmed", reply: "Right" }, "a1", now)).rejects.toThrow("already answered");
    expect(notifyUsers).not.toHaveBeenCalled();
  });
});

describe("report helpers", () => {
  it("is overdue only while unanswered and past its date", () => {
    expect(isOverdue({ status: "submitted", dueAt: "2026-12-18T15:59:59.000Z" }, now)).toBe(true);
    expect(isOverdue({ status: "resolved", dueAt: "2026-12-18T15:59:59.000Z" }, now)).toBe(false);
    expect(isOverdue({ status: "more_time", dueAt: "2026-12-22T15:59:59.000Z" }, now)).toBe(false);
  });

  it("belongs to whoever it was handed to, else the appeal's or event's owner", () => {
    const owners = { events: new Map([["e1", "a1"]]), appeals: new Map([["ap1", "a2"]]) };
    expect(reportOwner({ assignedTo: null }, { eventId: "e1", appealId: null }, owners)).toBe("a1");
    expect(reportOwner({ assignedTo: null }, { eventId: "", appealId: "ap1" }, owners)).toBe("a2");
    expect(reportOwner({ assignedTo: "a3" }, { eventId: "e1", appealId: null }, owners)).toBe("a3");
    expect(reportOwner({ assignedTo: null }, undefined, owners)).toBe("");
  });

  it("reads a stored report and compares it with the record's last change", () => {
    const r = reportFromDoc("d1", report);
    expect(r).toMatchObject({ id: "d1", status: "submitted", log: [{ kind: "submitted", text: "Wrong volume" }] });
    expect(correctedSince({ changedAt: null }, r)).toBe(false);
    expect(correctedSince({ changedAt: "2026-12-18T00:00:00.000Z" }, r)).toBe(true);
    expect(reportMessage({ kind: "processing" }, record)).toBeNull();
  });
});
