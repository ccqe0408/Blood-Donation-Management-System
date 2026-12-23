import { describe, it, expect, vi, beforeEach } from "vitest";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import { AppealEditClient } from "@/components/emergency/appeal-edit-client";
import { planEditNotices, updateAppeal } from "@/lib/data/appeal-changes";
import type { AppealRecord } from "@/lib/data/appeals";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");
vi.mock("@/lib/hooks/use-firestore-doc");
vi.mock("@/lib/auth/session", () => ({ useRequireAdmin: () => ({ id: "admin-1", role: "admin" }) }));
const push = vi.fn();
vi.mock("next/navigation", () => ({ useRouter: () => ({ push }), useSearchParams: () => new URLSearchParams() }));
vi.mock("next/dynamic", () => ({ default: () => () => null }));
vi.mock("@/lib/data/appeal-changes", async (original) => ({
  ...(await original<typeof import("@/lib/data/appeal-changes")>()),
  planEditNotices: vi.fn(async () => []),
  updateAppeal: vi.fn(async () => ({ notified: true })),
}));

const future = new Date(Date.now() + 5 * 86_400_000).toISOString();

function show(over: Partial<AppealRecord> = {}) {
  const appeal: AppealRecord = {
    id: "a1", hospital: "Hospital Selayang", bloodType: "O-", compatibleBloodTypes: ["O-"], hospitalAddress: "Jalan A",
    location: { lat: 3.2, lng: 101.6 }, unitsNeeded: 10, unitsCollected: 4, pledgeCount: 0, urgency: "high", appealType: "emergency",
    description: null, expiredAt: future, status: "active", createdBy: "x", ownerId: "x", createdAt: "2026-12-01T00:00:00.000Z", closedAt: null,
    alertCount: 1, lastAlertAt: "2026-12-01T00:00:00.000Z", urgencyRaisedAt: null, edits: [], ...over,
  };
  vi.mocked(useFirestoreDoc).mockReturnValue({ data: appeal, loading: false, error: null } as never);
  render(<AppealEditClient id="a1" />);
}

beforeEach(() => vi.clearAllMocks());

describe("Edit appeal", () => {
  it("saves a change and returns to the appeal", async () => {
    show();
    fireEvent.change(screen.getByRole("spinbutton", { name: /Units needed/ }), { target: { value: "12" } });
    fireEvent.click(screen.getByRole("button", { name: "Save changes" }));

    await waitFor(() => expect(push).toHaveBeenCalledWith("/emergency/view?id=a1&notice=edited"));
    expect(vi.mocked(updateAppeal).mock.calls[0][1]).toEqual(expect.objectContaining({ unitsNeeded: 12, expiredAt: future }));
  });

  it("will not go below the units already donated", async () => {
    show();
    fireEvent.change(screen.getByRole("spinbutton", { name: /Units needed/ }), { target: { value: "3" } });
    fireEvent.click(screen.getByRole("button", { name: "Save changes" }));

    expect(await screen.findByRole("alert")).toHaveTextContent("1 field needs changing.");
    expect(screen.getByText("4 units have been donated, so it cannot be less than 4.")).toBeInTheDocument();
    expect(updateAppeal).not.toHaveBeenCalled();
  });

  it("asks before telling donors who pledged", async () => {
    vi.mocked(planEditNotices).mockResolvedValueOnce([
      { userIds: ["p1", "p2"], title: "O- appeal: new place to donate", body: "Moved", titleMs: "", bodyMs: "" },
    ]);
    show();
    fireEvent.change(screen.getByRole("textbox", { name: "Blood bank / hospital" }), { target: { value: "Hospital Sungai Buloh" } });
    fireEvent.click(screen.getByRole("button", { name: "Save changes" }));

    const dialog = await screen.findByRole("dialog");
    expect(dialog).toHaveTextContent("2 donors who pledged will be told.");
    expect(updateAppeal).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", { name: "Save and notify" }));
    await waitFor(() => expect(updateAppeal).toHaveBeenCalled());
  });

  it("saves a phone and hours, and points out the old ones when the blood bank changes", async () => {
    show({ bankPhone: "03-6126 3333" });
    fireEvent.change(screen.getByRole("textbox", { name: "Blood bank / hospital" }), { target: { value: "Hospital Klang" } });
    expect(screen.getByText("Check these: they are still the ones for Hospital Selayang.")).toBeInTheDocument();
    fireEvent.change(screen.getByRole("textbox", { name: /Blood bank phone/ }), { target: { value: "03-3375 7000" } });
    expect(screen.queryByText(/Check these/)).not.toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "Save changes" }));
    await waitFor(() => expect(updateAppeal).toHaveBeenCalled());
    expect(vi.mocked(updateAppeal).mock.calls[0][1]).toEqual(expect.objectContaining({ bankPhone: "03-3375 7000", hoursEn: "", hoursMs: "" }));
  });

  it("only lets a fulfilled appeal ask for more units", () => {
    show({ unitsCollected: 10 });
    expect(screen.getByRole("textbox", { name: "Blood bank / hospital" })).toBeDisabled();
    expect(screen.getByRole("spinbutton", { name: /Units needed/ })).toBeEnabled();
  });

  it("does not edit a closed appeal", () => {
    show({ status: "closed" });
    expect(screen.getByText(/closed, so it can no longer be edited/)).toBeInTheDocument();
  });
});
