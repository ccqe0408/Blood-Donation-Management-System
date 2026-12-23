import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { KpiRow, donationFigures, formatVolume } from "@/components/dashboard/kpi-row";
import { appealFromDoc } from "@/lib/data/appeals";

vi.mock("@/lib/hooks/use-firestore-query");
const mocked = vi.mocked(useFirestoreQuery);

// The real client.ts calls getAuth()/getFirestore() against env-derived config,
// which throws (auth/invalid-api-key) when no Firebase env vars are set, as in
// this test environment. Mocked here per the existing convention in
// tests/unit/auth/sign-in.test.ts and tests/unit/hooks/use-user-name.test.tsx —
// this doesn't touch what's being asserted since useFirestoreQuery itself is
// mocked above and never actually subscribes.
vi.mock("@/lib/firebase/client", () => ({
  firestore: {},
}));
// KpiRow builds Firestore Query objects (collection/query/where/Timestamp) to
// pass into the (mocked) useFirestoreQuery hook. The real SDK functions
// validate their `firestore` argument is a genuine FirebaseFirestore instance,
// which the `{}` stub above is not — automock these so query-building is a
// no-op; the resulting query objects are never inspected, only forwarded to
// the mocked hook. Same automock pattern as tests/unit/auth/sign-in.test.ts.
vi.mock("firebase/firestore");

describe("formatVolume", () => {
  it("shows litres from 1,000 ml up", () => {
    expect(formatVolume(21600)).toEqual({ value: "21.6", unit: "L" });
    expect(formatVolume(2000)).toEqual({ value: "2", unit: "L" });
    expect(formatVolume(450)).toEqual({ value: "450", unit: "ml" });
  });
});

describe("KpiRow", () => {
  it("renders all four KPI values from fixture data", () => {
    // Call order inside KpiRow: donations since last month, events, open appeals.
    const day = (offset: number, hour: number) => {
      const d = new Date();
      return new Date(d.getFullYear(), d.getMonth(), d.getDate() + offset, hour);
    };
    const events = [
      { start: day(0, 0), end: day(0, 23), cancelled: false },
      { start: day(0, 0), end: day(0, 23), cancelled: true },
      { start: day(1, 9), end: day(1, 17), cancelled: false },
      { start: day(5, 9), end: day(5, 17), cancelled: false },
    ];
    const open = appealFromDoc("a1", { bloodType: "O-", unitsNeeded: 5, unitsCollected: 1, status: "active", expiredAt: new Date(Date.now() + 86400000) });
    // Met its target, so no longer counted as active.
    const met = appealFromDoc("a2", { bloodType: "A+", unitsNeeded: 2, unitsCollected: 2, status: "active", expiredAt: new Date(Date.now() + 86400000) });
    mocked
      .mockReturnValueOnce({ data: [
        { at: day(0, 0), ml: 200 }, { at: day(0, 0), ml: 300 }, { at: day(0, 0), ml: 0 },
      ], loading: false, error: null })
      .mockReturnValueOnce({ data: events, loading: false, error: null })
      .mockReturnValueOnce({ data: [open, met], loading: false, error: null });

    render(<KpiRow />);

    expect(screen.getByText("3")).toBeInTheDocument();
    expect(screen.getByText("Donations today")).toBeInTheDocument();
    expect(screen.getByText("500")).toBeInTheDocument();
    expect(screen.getByText("ml")).toBeInTheDocument();
    expect(screen.getByText("Collected this month")).toBeInTheDocument();
    expect(screen.getByText("2 upcoming")).toBeInTheDocument();
    expect(screen.getAllByText("1")).toHaveLength(2); // one event today, one active appeal
    expect(screen.getByText("Active appeals")).toBeInTheDocument();
    // Each card opens the list it was counted from, already filtered.
    const hrefs = screen.getAllByRole("link").map((a) => a.getAttribute("href"));
    expect(hrefs).toHaveLength(4);
    expect(hrefs[0]).toBe("/donations?range=today");
    expect(hrefs[1]).toBe("/donations?range=month");
    expect(hrefs[2]).toBe("/events?tab=all&range=today");
    expect(hrefs[3]).toBe("/emergency?tab=active");
  });

  it("leaves cancelled donation records out of today's count", () => {
    // Today's records map to 1 when they count and 0 when an admin cancelled them.
    mocked
      .mockReturnValueOnce({ data: [{ at: new Date(), ml: 450 }, null, { at: new Date(), ml: 450 }, { at: new Date(), ml: 450 }], loading: false, error: null })
      .mockReturnValueOnce({ data: [], loading: false, error: null })
      .mockReturnValueOnce({ data: [], loading: false, error: null });

    render(<KpiRow />);

    expect(screen.getByText("3")).toBeInTheDocument();
  });
});

describe("donationFigures", () => {
  it("compares today with yesterday and this month with the same stretch of last month", () => {
    const today = new Date(2026, 11, 14);
    const month = new Date(2026, 11, 1);
    const lastMonthEnd = new Date(2026, 10, 14, 10);
    const f = donationFigures([
      { at: new Date(2026, 11, 14, 9), ml: 450 },
      { at: new Date(2026, 11, 13, 9), ml: 450 },
      { at: new Date(2026, 11, 13, 15), ml: 350 },
      { at: new Date(2026, 10, 10), ml: 450 },
      { at: new Date(2026, 10, 20), ml: 450 }, // after the same point last month
      null,
    ], today, month, lastMonthEnd);
    expect(f).toEqual({ today: 1, yesterday: 2, monthMl: 1250, lastMonthMl: 450 });
  });
});
