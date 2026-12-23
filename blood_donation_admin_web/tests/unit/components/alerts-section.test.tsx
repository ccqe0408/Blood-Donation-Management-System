import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { AlertsSection, raiseAppealHref } from "@/components/dashboard/alerts-section";
import { useOpenReports, type OpenReport } from "@/lib/hooks/use-open-reports";
import { appealFromDoc } from "@/lib/data/appeals";
import { COLLECTION_TARGET_ML } from "@/lib/dashboard/blood-collection";

vi.mock("@/lib/hooks/use-firestore-query");
const mocked = vi.mocked(useFirestoreQuery);
vi.mock("@/lib/hooks/use-open-reports", () => ({ useOpenReports: vi.fn(() => ({ data: [], loading: false, error: null })) }));
const me = vi.hoisted(() => ({ id: "me", role: "admin" }));
vi.mock("@/lib/auth/session", () => ({ useRequireAdmin: () => me }));

// The real client.ts calls getAuth()/getFirestore() against env-derived config,
// which throws (auth/invalid-api-key) when no Firebase env vars are set, as in
// this test environment. Mocked here per the existing convention in
// tests/unit/auth/sign-in.test.ts, tests/unit/hooks/use-user-name.test.tsx,
// tests/unit/components/kpi-row.test.tsx, and
// tests/unit/components/blood-inventory-section.test.tsx — this doesn't touch
// what's being asserted since useFirestoreQuery itself is mocked above and
// never actually subscribes.
vi.mock("@/lib/firebase/client", () => ({
  firestore: {},
}));
// AlertsSection builds Firestore Query objects (collection/query/where/Timestamp)
// to pass into the (mocked) useFirestoreQuery hook. The real SDK functions
// validate their `firestore` argument is a genuine FirebaseFirestore instance,
// which the `{}` stub above is not — automock these so query-building is a
// no-op; the resulting query objects are never inspected, only forwarded to
// the mocked hook. Same automock pattern as tests/unit/components/kpi-row.test.tsx
// and tests/unit/components/blood-inventory-section.test.tsx.
vi.mock("firebase/firestore");

const tomorrow = new Date(Date.now() + 86400000);
const appeal = (id: string, extra: Record<string, unknown>) =>
  appealFromDoc(id, { unitsNeeded: 5, unitsCollected: 0, status: "active", expiredAt: tomorrow, ...extra });

// Every blood type at its collection target, so no low-collection alert shows.
const fullStock = Object.entries(COLLECTION_TARGET_ML).map(([bloodType, volumeMl]) => ({ bloodType, volumeMl, counts: true }));

describe("AlertsSection", () => {
  it("lists alerts most severe first, with the level written out", () => {
    // Call order inside AlertsSection: donationRecords (last 35 days), then
    // emergencyAppeals (status == "active").
    mocked
      .mockReturnValueOnce({
        // O+ at 500 ml is 6% of its target (Low); every other type is at target.
        data: fullStock.map((r) => (r.bloodType === "O+" ? { ...r, volumeMl: 500 } : r)),
        loading: false,
        error: null,
      })
      .mockReturnValueOnce({
        data: [
          appeal("a1", { bloodType: "A+", hospital: "General Hospital", unitsCollected: 3 }),
          appeal("a2", { bloodType: "O-", hospital: "City Clinic" }),
        ],
        loading: false,
        error: null,
      });

    render(<AlertsSection />);

    const items = screen.getAllByRole("link").map((l) => l.closest("p")!.textContent);
    expect(items).toEqual([
      "LowO- appeal at City Clinic: 0 of 5 units donated.View",
      "LowO+ collection: 500 of 9000 ml in the last 35 days.Raise appeal",
      "MediumA+ appeal at General Hospital: 3 of 5 units donated.View",
    ]);
  });

  it("shows the four most severe and says how many more there are", () => {
    mocked
      .mockReturnValueOnce({ data: [], loading: false, error: null })
      .mockReturnValueOnce({ data: [], loading: false, error: null });

    render(<AlertsSection />);

    expect(screen.getAllByRole("link")).toHaveLength(4);
    expect(screen.getByText("And 4 more alerts.")).toBeInTheDocument();
  });

  it("puts overdue donor reports first, for whoever should answer and super admins", () => {
    const open = (id: string, dueAt: string, ownerId: string) =>
      ({ report: { id, status: "submitted", dueAt }, record: { donorName: `Donor ${id}` }, ownerId }) as unknown as OpenReport;
    vi.mocked(useOpenReports).mockReturnValue({
      data: [open("d1", "2026-11-10T15:59:59.000Z", "me"), open("d2", "2026-11-05T15:59:59.000Z", "other"), open("d3", "2099-01-01T00:00:00.000Z", "me")],
      loading: false, error: null,
    });
    const lists = () => {
      mocked
        .mockReturnValueOnce({ data: fullStock, loading: false, error: null })
        .mockReturnValueOnce({ data: [], loading: false, error: null });
      const view = render(<AlertsSection />);
      const links = screen.getAllByRole("link").map((l) => [l.closest("p")!.textContent, l.getAttribute("href")]);
      view.unmount();
      return links;
    };
    expect(lists()).toEqual([["OverdueReport from Donor d1 about a donation record: the reply was due 10 Nov 2026.Reply", "/donations?report=open&record=d1"]]);
    me.role = "super_admin";
    expect(lists()).toEqual([["Overdue2 donor reports are past their reply date, the oldest since 5 Nov 2026.View", "/donations?report=open"]]);
    me.role = "admin";
    vi.mocked(useOpenReports).mockReturnValue({ data: [], loading: false, error: null });
  });

  it("offers to raise an appeal for a low blood type", () => {
    mocked
      .mockReturnValueOnce({
        data: fullStock.map((r) => (r.bloodType === "B-" ? { ...r, volumeMl: 0 } : r)),
        loading: false,
        error: null,
      })
      .mockReturnValueOnce({ data: [], loading: false, error: null });

    render(<AlertsSection />);

    expect(screen.getByText("B- collection: 0 of 450 ml in the last 35 days.")).toBeInTheDocument();
    expect(screen.getByText("Low")).toBeInTheDocument();
    expect(screen.getByRole("link", { name: "Raise appeal" })).toHaveAttribute("href", "/emergency/create?bloodType=B-&type=low_inventory&stock=low");
  });

  it("brings every short blood type into the appeal, the clicked one first", () => {
    expect(raiseAppealHref("A+", [{ type: "O-", level: "Medium" }, { type: "A+", level: "Medium" }]))
      .toBe("/emergency/create?bloodType=A%2B,O-&type=low_inventory&stock=medium");
    expect(raiseAppealHref("O-", [{ type: "O-", level: "Medium" }, { type: "B-", level: "Low" }]))
      .toBe("/emergency/create?bloodType=O-,B-&type=low_inventory&stock=low");
  });

  it("does not prompt for a blood type already under appeal, nor count a met or expired appeal", () => {
    mocked
      .mockReturnValueOnce({
        data: fullStock.map((r) => (r.bloodType === "B-" ? { ...r, volumeMl: 0 } : r)),
        loading: false,
        error: null,
      })
      .mockReturnValueOnce({
        data: [
          appeal("a1", { bloodType: "B-", hospital: "HKL" }),
          appeal("a2", { bloodType: "A+", hospital: "HSA", unitsCollected: 5 }),
          appeal("a3", { bloodType: "O+", hospital: "HPP", expiredAt: new Date(Date.now() - 3600000) }),
        ],
        loading: false,
        error: null,
      });

    render(<AlertsSection />);

    expect(screen.getByText("B- appeal at HKL: 0 of 5 units donated.")).toBeInTheDocument();
    expect(screen.queryByText(/B- collection/)).not.toBeInTheDocument();
    expect(screen.queryByText(/HSA|HPP/)).not.toBeInTheDocument();
  });

  it("shows the empty-state copy when every blood type has sufficient volume and there are no appeals", () => {
    mocked
      .mockReturnValueOnce({ data: fullStock, loading: false, error: null })
      .mockReturnValueOnce({ data: [], loading: false, error: null });

    render(<AlertsSection />);

    expect(screen.getByText("No alerts at this time.")).toBeInTheDocument();
  });
});
