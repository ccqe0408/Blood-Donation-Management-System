import { describe, it, expect, vi } from "vitest";
import { canRestore, laterChanges, restoreLines } from "@/lib/data/restore";
import type { AuditEntry } from "@/lib/data/audit-log";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");

const entry = (over: Partial<AuditEntry>): AuditEntry => ({
  id: "e1", actorId: "a1", action: "admin.edit", targetType: "admin", targetId: "x", targetLabel: "Siti",
  before: null, after: null, reason: null, at: "2026-12-10T02:00:00.000Z", ...over,
});
const fullEvent = {
  name: "Drive", organizer: "PDN", description: "", locationName: "Hall", address: "Jalan 1", state: "Johor", city: "Skudai", postcode: "81310",
  location: { lat: 1.5, lng: 103.6 }, startTime: "2027-01-01T01:00:00.000Z", endTime: "2027-01-01T05:00:00.000Z", maxCapacity: 50,
};

describe("restoring from the activity log", () => {
  it("offers restore only for changes it can put back in full", () => {
    expect(canRestore(entry({ action: "event.edit", before: fullEvent }))).toBe(true);
    // Logged before the full details were kept: no map pin, so not restorable.
    expect(canRestore(entry({ action: "event.edit", before: { name: "Drive", startTime: fullEvent.startTime, endTime: fullEvent.endTime } }))).toBe(false);
    expect(canRestore(entry({ action: "admin.role_change", before: { role: "Admin" } }))).toBe(true);
    expect(canRestore(entry({ action: "appeal.reassign", before: { owner: "Aminah", _ownerId: "a1" } }))).toBe(true);
    expect(canRestore(entry({ action: "appeal.reassign", before: { owner: "Aminah" } }))).toBe(false);
    expect(canRestore(entry({ action: "settings.email_domain", before: { adminEmailDomain: "" } }))).toBe(true);
    expect(canRestore(entry({ action: "donor.blood_type_confirm", before: { bloodType: "O+" } }))).toBe(false);
    expect(canRestore(entry({ action: "event.cancel", before: { status: "upcoming" } }))).toBe(false);
  });

  it("says what goes back, newest value first, without the ids kept for restoring", () => {
    expect(restoreLines(entry({ action: "event.reassign", before: { owner: "Aminah", _ownerId: "a1" }, after: { owner: "Badrul", _ownerId: "a2" } })))
      .toEqual(["owner: Badrul → Aminah"]);
    expect(restoreLines(entry({ action: "admin.role_change", before: { role: "admin" }, after: { role: "super_admin" } })))
      .toEqual(["role: Super admin → Admin"]);
  });

  it("warns about later changes to the same thing, but not views or exports or other things", () => {
    const e = entry({ id: "e1" });
    const all = [
      e,
      entry({ id: "e2", at: "2026-12-11T00:00:00.000Z" }),
      entry({ id: "e3", at: "2026-12-12T00:00:00.000Z", action: "admin.role_change" }),
      entry({ id: "e4", at: "2026-12-12T00:00:00.000Z", targetId: "other" }),
      entry({ id: "e5", at: "2026-12-09T00:00:00.000Z" }),
      entry({ id: "e6", at: "2026-12-13T00:00:00.000Z", action: "data.export" }),
    ];
    expect(laterChanges(e, all).map((o) => o.id)).toEqual(["e3", "e2"]);
  });
});
