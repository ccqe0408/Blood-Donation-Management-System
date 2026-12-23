import { describe, it, expect, vi } from "vitest";
import { fireEvent, render, screen } from "@testing-library/react";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import DonorsPage from "@/app/(dashboard)/donors/page";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");
vi.mock("@/lib/hooks/use-firestore-query");
vi.mock("next/navigation", () => ({ useSearchParams: () => new URLSearchParams() }));

const donor = (id: string, fullName: string, bloodNo: string, icPassport: string, bloodType = "O+", state = "") => ({
  id, fullName, bloodNo, icPassport, bloodType, dateOfBirth: null, weightKg: null, mobile: "", race: "", city: "", state,
});

describe("DonorsPage search", () => {
  it("finds a donor by IC or Blood No typed as read off the card", () => {
    vi.mocked(useFirestoreQuery).mockReturnValue({
      data: [donor("u1", "Ali", "BD-1A2B3C", "900101145678"), donor("u2", "Siti", "BD-FFFFFF", "A12345678")],
      loading: false, error: null,
    });
    render(<DonorsPage />);
    const search = screen.getByPlaceholderText(/Search by name/);

    for (const typed of ["900101-14-5678", "bd1a2b3c", "BD-1A2B3C", "bd-1a 2b"]) {
      fireEvent.change(search, { target: { value: typed } });
      expect(screen.getByText("Ali")).toBeInTheDocument();
      expect(screen.queryByText("Siti")).not.toBeInTheDocument();
    }
    fireEvent.change(search, { target: { value: "a1234" } });
    expect(screen.getByText("Siti")).toBeInTheDocument();
  });
});

describe("DonorsPage filters", () => {
  it("filters by several blood types and states", () => {
    vi.mocked(useFirestoreQuery).mockReturnValue({
      data: [
        donor("u1", "Ali", "BD-1", "1", "O-", "Selangor"),
        donor("u2", "Siti", "BD-2", "2", "A+", "Johor"),
        donor("u3", "Mei", "BD-3", "3", "B+", "Selangor"),
      ],
      loading: false, error: null,
    });
    render(<DonorsPage />);

    fireEvent.click(screen.getByRole("button", { name: /^Blood type/ }));
    fireEvent.click(screen.getByRole("option", { name: "O-" }));
    fireEvent.click(screen.getByRole("option", { name: "B+" }));
    expect(screen.getByText("2 donors")).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: /^State/ }));
    fireEvent.click(screen.getByRole("option", { name: "Selangor" }));
    expect(screen.getByText("Ali")).toBeInTheDocument();
    expect(screen.getByText("Mei")).toBeInTheDocument();
    expect(screen.queryByText("Siti")).not.toBeInTheDocument();
  });
});
