import { describe, it, expect, vi } from "vitest";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { RestoreDialog } from "@/components/activity/restore-dialog";
import type { AuditEntry } from "@/lib/data/audit-log";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");

const entry = (over: Partial<AuditEntry>): AuditEntry => ({
  id: "e1", actorId: "a1", action: "event.reassign", targetType: "event", targetId: "ev1", targetLabel: "Campus Drive",
  before: { owner: "Aminah", _ownerId: "a1" }, after: { owner: "Badrul", _ownerId: "a2" }, reason: null, at: "2026-12-10T02:00:00.000Z", ...over,
});

describe("RestoreDialog", () => {
  it("shows what goes back and warns about later changes before restoring", async () => {
    const onConfirm = vi.fn(async () => {});
    render(<RestoreDialog entry={entry({})} later={[entry({ id: "e2", action: "event.edit" }), entry({ id: "e3", action: "event.edit" })]}
      names={new Map([["a1", "Aminah"]])} onConfirm={onConfirm} onCancel={() => {}} />);
    expect(screen.getByText("owner: Badrul → Aminah")).toBeInTheDocument();
    expect(screen.getByRole("alert")).toHaveTextContent("There are 2 later changes to this.");
    fireEvent.click(screen.getByRole("button", { name: "Restore" }));
    await waitFor(() => expect(onConfirm).toHaveBeenCalled());
  });

  it("shows why a restore failed and stays open", async () => {
    render(<RestoreDialog entry={entry({})} later={[]} names={new Map()} onConfirm={async () => { throw new Error("It no longer exists."); }} onCancel={() => {}} />);
    expect(screen.queryByText(/later change/)).not.toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "Restore" }));
    expect(await screen.findByText("It no longer exists.")).toBeInTheDocument();
  });
});
