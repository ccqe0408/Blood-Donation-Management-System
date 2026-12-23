import { describe, it, expect, vi } from "vitest";
import { fireEvent, render, screen, within } from "@testing-library/react";
import DonationRecordsPage from "@/app/(dashboard)/donations/page";

const ts = (iso: string) => ({ toDate: () => new Date(iso) });
const DOCS: Record<string, { id: string; data: Record<string, unknown> }[]> = {
  donationRecords: [
    { id: "d1", data: { userId: "u1", eventId: "e1", eventName: "Campus Drive", bloodType: "O+", volumeMl: 450, donationDate: ts("2026-12-01T02:00:00Z"), createdAt: ts("2026-12-01T02:00:00Z"), recordedBy: "me", status: "active" } },
    { id: "d2", data: { userId: "u2", eventId: "", appealId: "ap1", eventName: "Hospital Selayang", bloodType: "O-", volumeMl: 450, donationDate: ts("2026-12-02T02:00:00Z"), createdAt: ts("2026-12-02T02:00:00Z"), recordedBy: "other", status: "active" } },
    { id: "d3", data: { userId: "u3", eventId: "e1", eventName: "Campus Drive", bloodType: "A+", volumeMl: 350, donationDate: ts("2026-12-03T02:00:00Z"), createdAt: ts("2026-12-03T02:00:00Z"), recordedBy: "me", status: "cancelled" } },
  ],
  donationReports: [
    { id: "d3", data: { userId: "u3", message: "I did donate", status: "submitted", dueAt: ts("2026-12-08T15:59:59Z"), log: [] } },
    { id: "d1", data: { userId: "u1", message: "Wrong volume", status: "processing", dueAt: ts("2099-12-08T15:59:59Z"), log: [] } },
  ],
  users: [
    { id: "u1", data: { fullName: "Ali", bloodNo: "BD-000001" } },
    { id: "u2", data: { fullName: "Siti", bloodNo: "BD-000002" } },
    { id: "u3", data: { fullName: "Mei", bloodNo: "BD-000003" } },
  ],
  admins: [{ id: "me", data: { fullName: "Qian" } }, { id: "other", data: { fullName: "Aminah" } }],
  emergencyAppeals: [
    { id: "ap1", data: { bloodType: "O-", compatibleBloodTypes: ["O-"], hospital: "Hospital Selayang", appealType: "emergency", unitsNeeded: 5, createdAt: ts("2026-11-30T00:00:00Z"), expiredAt: ts("2026-12-20T00:00:00Z"), status: "active" } },
  ],
  events: [
    { id: "e1", data: { name: "Campus Drive", locationName: "Hall", startTime: ts("2026-12-01T01:00:00Z"), endTime: ts("2026-12-01T09:00:00Z"), createdAt: ts("2026-11-01T00:00:00Z") } },
  ],
};

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore", () => ({ collection: (_db: unknown, path: string) => ({ path }), query: (q: unknown) => q, where: () => null }));
vi.mock("@/lib/hooks/use-firestore-query", () => ({
  useFirestoreQuery: (q: { path: string }, map: (d: { id: string; data: () => Record<string, unknown> }) => unknown) => ({
    data: (DOCS[q.path] ?? []).map((d) => map({ id: d.id, data: () => d.data })),
    loading: false,
    error: null,
  }),
}));
vi.mock("@/lib/auth/session", () => ({ useRequireAdmin: () => ({ id: "me", fullName: "Qian", role: "admin" }) }));
vi.mock("@/components/donations/donation-detail-dialog", () => ({ DonationDetailDialog: () => null }));
vi.mock("next/navigation", () => ({ useSearchParams: () => new URLSearchParams() }));

const donors = () => screen.getAllByRole("row").slice(1).map((r) => within(r).getAllByRole("cell")[2].textContent);

describe("Donation records page", () => {
  it("shows only recorded donations at first, numbered, with the appeal type", () => {
    render(<DonationRecordsPage />);
    expect(donors()).toEqual(["Siti", "Ali"]);
    expect(screen.getByText("2 records")).toBeInTheDocument();
    expect(screen.getByText("DON-2026-0001")).toBeInTheDocument();
    expect(screen.getByText("O- emergency appeal · Hospital Selayang")).toBeInTheDocument();
    expect(screen.getByText("EVT-2026-0001")).toBeInTheDocument();
  });

  it("lists only records with an unanswered donor report, earliest reply date first, cancelled ones too", () => {
    render(<DonationRecordsPage />);
    const button = screen.getByRole("button", { name: "Donor reports 2" });
    fireEvent.click(button);
    expect(button).toHaveAttribute("aria-pressed", "true");
    expect(donors()).toEqual(["Mei", "Ali"]);
    expect(screen.getByText("Donor report overdue")).toBeInTheDocument();
    expect(screen.getByText("Donor report")).toBeInTheDocument();
  });

  it("finds records by an event or appeal number", () => {
    render(<DonationRecordsPage />);
    fireEvent.change(screen.getByRole("textbox", { name: "Search records" }), { target: { value: "apl-2026-0001" } });
    expect(donors()).toEqual(["Siti"]);
    fireEvent.change(screen.getByRole("textbox", { name: "Search records" }), { target: { value: "EVT-2026" } });
    expect(donors()).toEqual(["Ali"]);
  });

  it("filters by source, with groups and single events", () => {
    render(<DonationRecordsPage />);
    fireEvent.click(screen.getByRole("button", { name: "Source: All sources" }));
    fireEvent.click(screen.getByRole("option", { name: "Emergency appeals" }));
    expect(donors()).toEqual(["Siti"]);
    fireEvent.click(screen.getByRole("option", { name: "Emergency appeals" }));
    fireEvent.change(screen.getByRole("textbox", { name: "Find an event or appeal" }), { target: { value: "campus" } });
    fireEvent.click(screen.getByRole("option", { name: /Campus Drive · 1 Dec · EVT-0001/ }));
    expect(donors()).toEqual(["Ali"]);
  });

  it("keeps blood type, status and recorder behind More filters, with a count", () => {
    render(<DonationRecordsPage />);
    expect(screen.queryByRole("combobox", { name: "Status" })).not.toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: /More filters/ }));
    fireEvent.change(screen.getByRole("combobox", { name: "Status" }), { target: { value: "all" } });
    expect(donors()).toEqual(["Mei", "Siti", "Ali"]);
    expect(screen.getByRole("cell", { name: /^Cancelled/ })).toBeInTheDocument();

    fireEvent.click(screen.getByRole("button", { name: "Recorded by: Recorded by anyone" }));
    const options = within(screen.getByRole("listbox", { name: "Recorded by" })).getAllByRole("option").map((o) => o.textContent);
    expect(options[0]).toBe("Me (Qian)");
    fireEvent.click(screen.getByRole("option", { name: "Me (Qian)" }));
    expect(donors()).toEqual(["Mei", "Ali"]);
    expect(screen.getByRole("button", { name: /More filters/ })).toHaveTextContent("2");
  });
});
