import { describe, it, expect, vi } from "vitest";
import { render, screen } from "@testing-library/react";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { AppealDetailClient } from "@/components/emergency/appeal-detail-client";
import type { AppealRecord } from "@/lib/data/appeals";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");
vi.mock("@/lib/hooks/use-firestore-doc");
vi.mock("@/lib/hooks/use-firestore-query");
vi.mock("@/lib/auth/session", () => ({ useRequireAdmin: () => ({ id: "admin-1", role: "admin" }) }));
vi.mock("next/navigation", () => ({ useSearchParams: () => new URLSearchParams() }));

const future = new Date(Date.now() + 5 * 86_400_000).toISOString();
const past = new Date(Date.now() - 86_400_000).toISOString();

function show(over: Partial<AppealRecord>) {
  const appeal: AppealRecord = {
    id: "a1", hospital: "Hospital Selayang", bloodType: "O-", compatibleBloodTypes: ["O-"], hospitalAddress: "", location: null,
    unitsNeeded: 10, unitsCollected: 2, pledgeCount: 0, urgency: "normal", appealType: "emergency",
    description: null, expiredAt: future, status: "active", createdBy: "x", ownerId: "x", createdAt: past, closedAt: null, alertCount: 1, lastAlertAt: "2026-12-01T00:00:00.000Z", urgencyRaisedAt: null, edits: [], ...over,
  };
  vi.mocked(useFirestoreDoc).mockReturnValue({ data: appeal, loading: false, error: null } as never);
  vi.mocked(useFirestoreQuery).mockReturnValue({ data: [], loading: false, error: null });
  render(<AppealDetailClient id="a1" />);
}

describe("Close Appeal button", () => {
  it("shows while the appeal is active", () => {
    show({});
    expect(screen.getByRole("button", { name: "Close Appeal" })).toBeInTheDocument();
  });

  it("is hidden once the appeal is fulfilled or expired, though stored as active", () => {
    show({ unitsCollected: 10 });
    expect(screen.queryByRole("button", { name: "Close Appeal" })).not.toBeInTheDocument();
  });

  it("is hidden once the deadline has passed", () => {
    show({ expiredAt: past });
    expect(screen.queryByRole("button", { name: "Close Appeal" })).not.toBeInTheDocument();
  });
});

describe("Appeal actions", () => {
  it("offers Edit except for closed appeals", () => {
    show({});
    expect(screen.getByRole("link", { name: "Edit" })).toHaveAttribute("href", "/emergency/edit?id=a1");
  });

  it("has no Edit for a closed appeal", () => {
    show({ status: "closed" });
    expect(screen.queryByRole("link", { name: "Edit" })).not.toBeInTheDocument();
  });

  it("lets the admin notify again once the wait is over, and raise the urgency", () => {
    show({ urgency: "normal", lastAlertAt: new Date(Date.now() - 25 * 3_600_000).toISOString() });
    expect(screen.getByRole("button", { name: "Notify again" })).toBeEnabled();
    expect(screen.getByText(/1 of 3 sent/)).toBeInTheDocument();
    expect(screen.getByRole("button", { name: "Raise to Urgent" })).toBeInTheDocument();
  });

  it("explains why Notify again is not available yet", () => {
    show({ urgency: "critical", lastAlertAt: new Date().toISOString() });
    expect(screen.getByRole("button", { name: "Notify again" })).toBeDisabled();
    expect(screen.getByText(/can be sent again 3 hours after the last alert/)).toBeInTheDocument();
    expect(screen.queryByRole("button", { name: /Raise to/ })).not.toBeInTheDocument();
  });

  it("shows the edit history, newest first", () => {
    show({ edits: [
      { at: "2026-12-10T02:00:00.000Z", by: "x", changes: ["Units 8 → 10"] },
      { at: "2026-12-12T02:00:00.000Z", by: "x", changes: ["Notes changed"] },
    ] });
    const items = screen.getByText("Edit history").parentElement!.querySelectorAll("ol > li");
    expect([...items].map((li) => li.textContent)).toEqual([
      expect.stringContaining("Notes changed"), expect.stringContaining("Units 8 → 10"),
    ]);
  });
});
