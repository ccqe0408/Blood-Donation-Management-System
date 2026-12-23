import { describe, it, expect, vi, beforeEach } from "vitest";
import { fireEvent, render, screen, within } from "@testing-library/react";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import AppealsListPage from "@/app/(dashboard)/emergency/page";
import type { AppealRecord } from "@/lib/data/appeals";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");
vi.mock("@/lib/hooks/use-firestore-query");
let search = new URLSearchParams();
vi.mock("next/navigation", () => ({ useSearchParams: () => search }));
vi.mock("@/lib/auth/session", () => ({ useRequireAdmin: () => ({ id: "a", role: "admin" }) }));

const DAY = 86_400_000;
const inDays = (n: number) => new Date(Date.now() + n * DAY).toISOString();

function appeal(id: string, hospital: string, over: Partial<AppealRecord> = {}): AppealRecord {
  return {
    id, hospital, bloodType: "O-", compatibleBloodTypes: ["O-"], hospitalAddress: "", location: null,
    unitsNeeded: 10, unitsCollected: 0, pledgeCount: 0, urgency: "normal", appealType: "emergency",
    description: null, expiredAt: inDays(5), status: "active", createdBy: "a", ownerId: "a", createdAt: inDays(-1), closedAt: null, alertCount: 1, lastAlertAt: "2026-12-01T00:00:00.000Z", urgencyRaisedAt: null, edits: [],
    ...over,
  };
}

const hospitals = () => screen.getAllByRole("row").slice(1).map((r) => within(r).getAllByRole("cell")[2]!.textContent);

describe("Appeals list", () => {
  beforeEach(() => {
    search = new URLSearchParams();
    window.history.replaceState(null, "", "/emergency");
    vi.mocked(useFirestoreQuery).mockReturnValue({
      data: [
        appeal("1", "Normal later", { expiredAt: inDays(6) }),
        appeal("2", "Critical", { urgency: "critical", expiredAt: inDays(9) }),
        appeal("3", "Normal sooner", { expiredAt: inDays(2) }),
        appeal("4", "Done", { unitsCollected: 10 }),
        appeal("5", "Closed", { status: "closed", closedAt: inDays(-2) }),
        appeal("6", "Due soon, behind", { bloodType: "A-", urgency: "high", expiredAt: inDays(2), unitsCollected: 3 }),
      ],
      loading: false, error: null,
    });
  });

  it("is called Appeals", () => {
    render(<AppealsListPage />);
    expect(screen.getByRole("heading", { name: "Appeals" })).toBeInTheDocument();
  });

  it("lists active appeals by urgency, then the soonest deadline", () => {
    render(<AppealsListPage />);
    expect(hospitals()).toEqual(["Critical", "Due soon, behind", "Normal sooner", "Normal later"]);
  });

  it("sorts by a column when its header is clicked, and reverses on the next click", () => {
    render(<AppealsListPage />);
    const header = screen.getByRole("button", { name: "Blood bank" });
    fireEvent.click(header);
    expect(hospitals()).toEqual(["Critical", "Due soon, behind", "Normal later", "Normal sooner"]);
    expect(header.closest("th")).toHaveAttribute("aria-sort", "ascending");
    fireEvent.click(header);
    expect(hospitals()).toEqual(["Normal sooner", "Normal later", "Due soon, behind", "Critical"]);
  });

  it("has an All tab that shows every appeal with a Status column", () => {
    render(<AppealsListPage />);
    expect(screen.queryByRole("button", { name: "Status" })).not.toBeInTheDocument();
    fireEvent.click(screen.getByRole("tab", { name: /All/ }));
    expect(hospitals()).toHaveLength(6);
    expect(screen.getByRole("button", { name: "Status" })).toBeInTheDocument();
    expect(screen.getByText("Fulfilled", { selector: "span" })).toBeInTheDocument();
  });

  it("filters by several blood types at once and writes the filters to the address", () => {
    render(<AppealsListPage />);
    fireEvent.click(screen.getByRole("button", { name: /^Blood type:/ }));
    fireEvent.click(screen.getByRole("option", { name: "A-" }));
    expect(hospitals()).toEqual(["Due soon, behind"]);
    fireEvent.click(screen.getByRole("option", { name: "O-" }));
    expect(hospitals()).toHaveLength(4);
    expect(screen.getByRole("button", { name: /^Blood type:/ })).toHaveTextContent("O-, A-");
    expect(window.location.search).toBe("?blood=O-%2CA-");
  });

  it("opens with the filters from the address", () => {
    search = new URLSearchParams("tab=all&urgency=critical,high");
    render(<AppealsListPage />);
    expect(screen.getByRole("tab", { name: /All/ })).toHaveAttribute("aria-selected", "true");
    expect(hospitals()).toEqual(["Critical", "Due soon, behind"]);
  });

  it("shows only appeals that need attention: due within 3 days, under half donated", () => {
    render(<AppealsListPage />);
    const button = screen.getByRole("button", { name: /Needs attention/ });
    expect(button).toHaveTextContent("2");
    fireEvent.click(button);
    expect(button).toHaveAttribute("aria-pressed", "true");
    expect(hospitals()).toEqual(["Due soon, behind", "Normal sooner"]);
  });

  it("filters by deadline", () => {
    render(<AppealsListPage />);
    fireEvent.click(screen.getByRole("button", { name: "Deadline: Any deadline" }));
    fireEvent.click(screen.getByRole("radio", { name: "Due in 3 days" }));
    expect(hospitals()).toEqual(["Due soon, behind", "Normal sooner"]);
    expect(screen.getByRole("button", { name: "Deadline: Due in 3 days" })).toBeInTheDocument();

    // A custom range shows two date boxes.
    fireEvent.click(screen.getByRole("button", { name: "Deadline: Due in 3 days" }));
    fireEvent.click(screen.getByRole("radio", { name: "Custom deadline range" }));
    expect(screen.getByLabelText("Deadline from")).toBeInTheDocument();
    expect(screen.getByLabelText("Deadline to")).toBeInTheDocument();
  });
});

describe("Appeals list numbers", () => {
  it("numbers appeals in the order they were created and finds them by number", () => {
    vi.mocked(useFirestoreQuery).mockReturnValue({
      data: [
        appeal("late", "Later", { createdAt: "2026-12-10T00:00:00.000Z" }),
        appeal("early", "Earlier", { createdAt: "2026-12-01T00:00:00.000Z" }),
      ],
      loading: false,
      error: null,
    });
    render(<AppealsListPage />);

    expect(screen.getByText("APL-2026-0001").closest("tr")).toHaveTextContent("Earlier");
    fireEvent.change(screen.getByRole("textbox", { name: "Search appeals" }), { target: { value: "apl-2026-0002" } });
    expect(hospitals()).toEqual(["Later"]);
  });
});
