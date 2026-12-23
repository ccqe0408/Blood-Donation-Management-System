import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { BloodInventorySection } from "@/components/dashboard/blood-inventory-section";

vi.mock("@/lib/hooks/use-firestore-query");
const mocked = vi.mocked(useFirestoreQuery);

// The real client.ts calls getAuth()/getFirestore() against env-derived config,
// which throws (auth/invalid-api-key) when no Firebase env vars are set, as in
// this test environment. Mocked here per the existing convention in
// tests/unit/auth/sign-in.test.ts, tests/unit/hooks/use-user-name.test.tsx, and
// tests/unit/components/kpi-row.test.tsx — this doesn't touch what's being
// asserted since useFirestoreQuery itself is mocked above and never actually
// subscribes.
vi.mock("@/lib/firebase/client", () => ({
  firestore: {},
}));
// BloodInventorySection builds Firestore Query objects (collection/query/where/Timestamp)
// to pass into the (mocked) useFirestoreQuery hook. The real SDK functions
// validate their `firestore` argument is a genuine FirebaseFirestore instance,
// which the `{}` stub above is not — automock these so query-building is a
// no-op; the resulting query objects are never inspected, only forwarded to
// the mocked hook. Same automock pattern as tests/unit/components/kpi-row.test.tsx.
vi.mock("firebase/firestore");

describe("BloodInventorySection", () => {
  it("measures each type against its own target", () => {
    mocked.mockReturnValue({
      data: [
        { bloodType: "O+", volumeMl: 500, counts: true }, // 6% of 9000 -> Low
        { bloodType: "AB-", volumeMl: 450, counts: true }, // one bag meets the rare type's 450 -> Sufficient
      ],
      loading: false,
      error: null,
    });

    render(<BloodInventorySection />);

    expect(screen.getByText("500 / 9000 ml")).toBeInTheDocument();
    expect(screen.getByText("450 / 450 ml")).toBeInTheDocument();
    expect(screen.getByText("Sufficient")).toBeInTheDocument();
    // O+ and the six types with nothing collected are all Low.
    expect(screen.getAllByText("Low")).toHaveLength(7);
  });

  it("leaves a cancelled record out of the totals", () => {
    mocked.mockReturnValue({
      data: [
        { bloodType: "O+", volumeMl: 500, counts: true },
        { bloodType: "O+", volumeMl: 4500, counts: false }, // recorded by mistake, then cancelled
      ],
      loading: false,
      error: null,
    });

    render(<BloodInventorySection />);

    expect(screen.getByText("500 / 9000 ml")).toBeInTheDocument();
  });

  it("shows the empty-state copy when there are no records", () => {
    mocked.mockReturnValue({ data: [], loading: false, error: null });
    render(<BloodInventorySection />);
    expect(screen.getByText("No donations in the last 35 days.")).toBeInTheDocument();
  });
});
