import { describe, expect, it } from "vitest";
import { onSiteSummary } from "@/lib/data/on-site";

describe("onSiteSummary", () => {
  const summary = onSiteSummary({
    bookedUserIds: new Set(["booked-donated", "booked-deferred", "booked-waiting", "booked-absent"]),
    checkIns: [
      { userId: "walk-in-late", checkedInAt: "2026-11-01T03:00:00.000Z", booked: false },
      { userId: "booked-waiting", checkedInAt: "2026-11-01T02:00:00.000Z", booked: true },
      { userId: "booked-donated", checkedInAt: "2026-11-01T01:00:00.000Z", booked: true },
    ],
    // Recorded without a check-in: still counts as arrived.
    donatedUserIds: new Set(["booked-donated", "walk-in-donated"]),
    deferredUserIds: new Set(["booked-deferred"]),
  });

  it("counts the same way as the admin app", () => {
    expect(summary).toMatchObject({ booked: 4, arrived: 5, donated: 2, deferred: 1, notArrived: 1 });
  });

  it("lists who is waiting in the order they checked in", () => {
    expect(summary.waitingUserIds).toEqual(["booked-waiting", "walk-in-late"]);
  });

  it("gives each donor's outcome, a donation outranking a deferral", () => {
    expect(summary.stateOf("booked-donated")).toBe("donated");
    expect(summary.stateOf("booked-deferred")).toBe("deferred");
    expect(summary.stateOf("booked-waiting")).toBe("waiting");
    expect(summary.stateOf("booked-absent")).toBe("not_arrived");
    const both = onSiteSummary({
      bookedUserIds: new Set(), checkIns: [], donatedUserIds: new Set(["x"]), deferredUserIds: new Set(["x"]),
    });
    expect(both.stateOf("x")).toBe("donated");
    expect(both.deferred).toBe(0);
  });
});
