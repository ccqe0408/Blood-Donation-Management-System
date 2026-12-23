import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { RecentDonationsSection } from "@/components/dashboard/recent-donations-section";

vi.mock("@/lib/firebase/client", () => ({ firestore: {} }));
vi.mock("firebase/firestore");
vi.mock("@/lib/hooks/use-firestore-query");
vi.mock("@/lib/hooks/use-user-name", () => ({ useUserName: () => ({ data: "Donor" }) }));

let nextId = 0;
const record = (bloodType: string, volumeMl: number, cancelled = false) => ({
  id: `r${++nextId}`, cancelled, bloodType, volumeMl, date: new Date(), location: "Hall", userId: "u1",
});

describe("RecentDonationsSection", () => {
  it("leaves out donations that were cancelled, as the rest of the dashboard does", () => {
    vi.mocked(useFirestoreQuery).mockReturnValue({
      data: [record("B+", 350, true), record("O+", 450), record("A-", 350)],
      loading: false,
      error: null,
    } as never);

    render(<RecentDonationsSection />);

    expect(screen.queryByText("B+ 350 ml")).not.toBeInTheDocument();
    expect(screen.getByText("O+ 450 ml")).toBeInTheDocument();
    expect(screen.getByText("A- 350 ml")).toBeInTheDocument();
  });

  it("lists at most five", () => {
    vi.mocked(useFirestoreQuery).mockReturnValue({
      data: Array.from({ length: 8 }, (_, i) => record("O+", 300 + i)),
      loading: false,
      error: null,
    } as never);

    render(<RecentDonationsSection />);

    expect(screen.getAllByText(/^O\+ \d+ ml$/)).toHaveLength(5);
  });

  it("opens each donation's record, and has a View all link", () => {
    vi.mocked(useFirestoreQuery).mockReturnValue({ data: [record("O+", 450)], loading: false, error: null } as never);

    render(<RecentDonationsSection />);

    const row = screen.getByText("O+ 450 ml").closest("a")!;
    expect(row.getAttribute("href")).toMatch(/^\/donations\?record=r\d+$/);
    expect(screen.getByRole("link", { name: "View all" })).toHaveAttribute("href", "/donations");
  });
});
