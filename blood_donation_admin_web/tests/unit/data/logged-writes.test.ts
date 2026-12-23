import { describe, it, expect, vi } from "vitest";
import { writeBatch } from "firebase/firestore";
import { saveLogged } from "@/lib/data/audit-log";

const batch = { set: vi.fn(), update: vi.fn(), commit: vi.fn(async () => {}) };
vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: { currentUser: { uid: "admin1" } }, firebaseApp: {} }));
vi.mock("firebase/firestore", () => ({
  collection: vi.fn((_db: unknown, path: string) => ({ path })),
  doc: vi.fn((parent: { path?: string }, ...path: string[]) => (path.length ? { path: path.join("/") } : { id: "log1", path: `${parent.path}/log1` })),
  writeBatch: vi.fn(() => batch),
  serverTimestamp: vi.fn(() => "SERVER_TIME"),
  setDoc: vi.fn(),
}));

describe("saving a change with its activity-log entry", () => {
  it("writes the change and the entry together, the change naming the entry, so the rules can check it", async () => {
    await saveLogged({ path: "events/e1" } as never, { name: "Renamed" }, {
      action: "event.edit", targetType: "event", targetId: "e1", targetLabel: "Drive", before: { name: "Drive" }, after: { name: "Renamed" },
    });
    expect(writeBatch).toHaveBeenCalledTimes(1);
    expect(batch.update).toHaveBeenCalledWith({ path: "events/e1" }, { name: "Renamed", logId: "log1" });
    expect(batch.set).toHaveBeenCalledWith({ id: "log1", path: "auditLog/log1" }, expect.objectContaining({
      actorId: "admin1", action: "event.edit", targetId: "e1", at: "SERVER_TIME",
    }));
    expect(batch.commit).toHaveBeenCalledTimes(1);
  });

  it("can create the document instead of updating it", async () => {
    batch.set.mockClear();
    await saveLogged({ path: "settings/console" } as never, { adminEmailDomain: "" }, {
      action: "settings.email_domain", targetType: "settings", targetId: "console", targetLabel: "Admin email domain",
    }, "set");
    expect(batch.set).toHaveBeenCalledWith({ path: "settings/console" }, { adminEmailDomain: "", logId: "log1" });
  });
});
