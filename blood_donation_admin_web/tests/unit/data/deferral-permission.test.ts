import { describe, expect, it, vi } from "vitest";
import { canCancelDeferral } from "@/lib/data/deferrals";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));

describe("canCancelDeferral", () => {
  it("allows whoever recorded it and any super admin, nobody else", () => {
    const d = { recordedBy: "a1" };
    expect(canCancelDeferral(d, { id: "a1", role: "admin" })).toBe(true);
    expect(canCancelDeferral(d, { id: "a2", role: "admin" })).toBe(false);
    expect(canCancelDeferral(d, { id: "s1", role: "super_admin" })).toBe(true);
  });
});
