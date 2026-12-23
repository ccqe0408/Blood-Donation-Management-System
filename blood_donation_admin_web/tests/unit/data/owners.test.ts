import { describe, it, expect, vi, beforeEach } from "vitest";
import { updateDoc } from "firebase/firestore";
import { setOwner, transferAll } from "@/lib/data/owners";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
// Changes are saved with their log entry; here they show as the plain write.
vi.mock("@/lib/data/audit-log", async (orig) => (await import("../helpers/plain-logged-writes")).withPlainLoggedWrites(await orig<object>()));
vi.mock("firebase/firestore", () => ({
  doc: vi.fn((_db: unknown, ...path: string[]) => ({ path: path.join("/") })),
  updateDoc: vi.fn(async () => {}),
  collection: vi.fn(), setDoc: vi.fn(), serverTimestamp: vi.fn(),
}));

const names = new Map([["a1", "Aminah"], ["a2", "Badrul"]]);
beforeEach(() => vi.mocked(updateDoc).mockClear());

describe("owners", () => {
  it("hands an event or appeal to another admin, and does nothing when it is theirs already", async () => {
    await setOwner({ kind: "appeal", id: "ap1", label: "O- appeal", ownerId: "a1" }, "a2", names);
    expect(updateDoc).toHaveBeenCalledWith({ path: "emergencyAppeals/ap1" }, { ownerId: "a2" });
    await setOwner({ kind: "event", id: "e1", label: "Drive", ownerId: "a2" }, "a2", names);
    expect(updateDoc).toHaveBeenCalledTimes(1);
  });

  it("hands a donor's report over by naming who answers it", async () => {
    await setOwner({ kind: "report", id: "d1", label: "Report", ownerId: "a1" }, "a2", names);
    expect(updateDoc).toHaveBeenCalledWith({ path: "donationReports/d1" }, { assignedTo: "a2" });
  });

  it("hands over everything before an account is switched off", async () => {
    const moved = await transferAll([
      { kind: "event", id: "e1", label: "Drive", ownerId: "a1" },
      { kind: "appeal", id: "ap1", label: "O- appeal", ownerId: "a1" },
    ], "a2", names);
    expect(moved).toBe(2);
    expect(updateDoc).toHaveBeenCalledWith({ path: "events/e1" }, { ownerId: "a2" });
  });
});
