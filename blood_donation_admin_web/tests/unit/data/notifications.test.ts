import { describe, it, expect, vi, beforeEach } from "vitest";
import { writeBatch } from "firebase/firestore";
import { correctionTemplate, notifyUsers, sentNoticeFrom, withdrawNotices, withdrawProblem, type NotificationMessage } from "@/lib/data/notifications";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: { currentUser: { uid: "admin1" } }, firebaseApp: {} }));
vi.mock("firebase/firestore", () => ({
  collection: vi.fn((_db: unknown, ...path: string[]) => ({ path: path.join("/") })),
  doc: vi.fn((parent: { path?: string }, ...path: string[]) =>
    path.length === 0 ? { id: "n1", path: `${parent.path}/n1` } : { id: path[path.length - 1], path: path.join("/") }),
  serverTimestamp: vi.fn(() => "SERVER_TIME"),
  writeBatch: vi.fn(),
}));

type Write = { path: string; data: Record<string, unknown> };
let batches: Write[][];

beforeEach(() => {
  batches = [];
  vi.mocked(writeBatch).mockImplementation(() => {
    const writes: Write[] = [];
    batches.push(writes);
    return {
      set: (ref: { path: string }, data: Record<string, unknown>) => { writes.push({ path: ref.path, data }); },
      update: (ref: { path: string }, data: Record<string, unknown>) => { writes.push({ path: ref.path, data }); },
      commit: async () => {},
    } as unknown as ReturnType<typeof writeBatch>;
  });
});

const message: NotificationMessage = {
  title: "Urgent: O- Blood Needed", body: "b", titleMs: "t", bodyMs: "b", type: "emergency",
  relatedId: "r1", priority: "high", targetBloodTypes: ["O-"],
};

describe("notifyUsers", () => {
  it("writes one shared notification, who got it, and a delivery for each donor", async () => {
    expect(await notifyUsers(["u1", "u2", "u3"], message)).toBe("n1");

    const writes = batches.flat();
    expect(writes).toHaveLength(5);
    expect(writes[0]).toEqual({ path: "notifications/n1", data: { ...message, createdAt: "SERVER_TIME" } });
    // Admins only: kept so a notice sent by mistake can be withdrawn for exactly these donors.
    expect(writes[1]).toEqual({ path: "notificationRecipients/n1", data: {
      relatedId: "r1", type: "emergency", title: message.title, userIds: ["u1", "u2", "u3"], count: 3, sentBy: "admin1", sentAt: "SERVER_TIME",
    } });
    expect(writes.slice(2).map((w) => w.path)).toEqual([
      "users/u1/notifications/n1", "users/u2/notifications/n1", "users/u3/notifications/n1",
    ]);
    expect(writes[2].data).toEqual({ read: false, receivedAt: "SERVER_TIME" });
  });

  it("splits a large fan-out into batches of at most 500 writes", async () => {
    const donors = Array.from({ length: 1200 }, (_, i) => `u${i}`);

    await notifyUsers(donors, message);

    expect(batches.length).toBeGreaterThan(1);
    expect(batches.every((b) => b.length <= 500)).toBe(true);
    expect(batches.flat()).toHaveLength(1202);
  });

  it("writes nothing when nobody is to be notified", async () => {
    await notifyUsers([], message);
    expect(batches).toHaveLength(0);
  });
});

describe("withdrawing a notice sent by mistake", () => {
  const sent = (id: string, userIds: string[] | null, extra: Record<string, unknown> = {}) =>
    sentNoticeFrom(id, { title: `Notice ${id}`, type: "emergency", relatedId: "ap1", ...extra }, userIds ? { userIds, sentBy: "admin1" } : null);

  it("can only withdraw a notice once, not a correction, and only when it knows who got it", () => {
    expect(withdrawProblem(sent("a", ["u1"]))).toBeNull();
    expect(withdrawProblem(sent("a", ["u1"], { withdrawn: true }))).toBe("Already withdrawn.");
    expect(withdrawProblem(sent("a", ["u1"], { correctionOf: "x" }))).toBe("This is a correction.");
    expect(withdrawProblem(sent("a", null))).toMatch("cannot be withdrawn here");
  });

  it("starts the correction from a template naming the notice", () => {
    expect(correctionTemplate([{ title: "O- needed" }]).body).toBe('"O- needed" was sent by mistake. Please ignore it. We are sorry for any confusion.');
    expect(correctionTemplate([{ title: "a" }, { title: "b" }]).body).toMatch("the 2 earlier notices");
  });

  it("sends one correction to everyone who got any of them, then marks each withdrawn with the reason", async () => {
    const result = await withdrawNotices([sent("a", ["u1", "u2"]), sent("b", ["u2", "u3"])], " Wrong blood type ", correctionTemplate([{ title: "x" }]), { targetType: "appeal", targetLabel: "O- appeal" });
    expect(result).toEqual({ withdrawn: 2, told: 3 });
    const writes = batches.flat();
    const correction = writes.find((w) => w.path === "notifications/n1")!;
    expect(correction.data).toMatchObject({ type: "correction", relatedId: "ap1", correctionOf: "a" });
    expect(writes.filter((w) => w.path.startsWith("users/")).map((w) => w.path)).toEqual(["users/u1/notifications/n1", "users/u2/notifications/n1", "users/u3/notifications/n1"]);
    const marked = writes.filter((w) => w.path === "notifications/a" || w.path === "notifications/b");
    expect(marked.map((w) => w.data)).toEqual([
      expect.objectContaining({ withdrawn: true, withdrawnBy: "admin1", withdrawReason: "Wrong blood type", correctionId: "n1", logId: "n1" }),
      expect.objectContaining({ withdrawn: true, correctionId: "n1" }),
    ]);
    // Each withdrawal is logged in the same write, against the appeal.
    expect(writes.filter((w) => w.path === "auditLog/n1").map((w) => w.data)).toEqual([
      expect.objectContaining({ action: "notice.withdraw", targetType: "appeal", targetId: "ap1", reason: "Wrong blood type" }),
      expect.objectContaining({ action: "notice.withdraw" }),
    ]);
  });

  it("needs a reason and a correction, and something it can withdraw", async () => {
    const t = correctionTemplate([{ title: "x" }]);
    await expect(withdrawNotices([sent("a", ["u1"])], " ", t, { targetType: "appeal", targetLabel: "" })).rejects.toThrow("Say why");
    await expect(withdrawNotices([sent("a", ["u1"])], "Oops", { ...t, body: " " }, { targetType: "appeal", targetLabel: "" })).rejects.toThrow("Write the correction");
    await expect(withdrawNotices([sent("a", null)], "Oops", t, { targetType: "appeal", targetLabel: "" })).rejects.toThrow("nothing here");
    expect(batches).toHaveLength(0);
  });
});
