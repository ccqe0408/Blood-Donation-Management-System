import { describe, it, expect, vi } from "vitest";
import { fireEvent, render, screen } from "@testing-library/react";
import { noticesFromEntry } from "@/components/notices/withdraw-from-log";
import { CloseAppealDialog } from "@/components/emergency/close-appeal-dialog";
import { sentNoticeFrom } from "@/lib/data/notifications";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");

const at = (iso: string) => ({ toDate: () => new Date(iso) });

describe("withdrawing from the activity log", () => {
  it("finds the notices an action sent: same thing, within ten minutes after, not corrections", () => {
    const notices = [
      sentNoticeFrom("a", { title: "Alert", createdAt: at("2026-12-10T02:00:20Z") }, { userIds: ["u1"] }),
      sentNoticeFrom("b", { title: "Later reminder", createdAt: at("2026-12-10T05:00:00Z") }, { userIds: ["u1"] }),
      sentNoticeFrom("c", { title: "Correction", createdAt: at("2026-12-10T02:03:00Z"), correctionOf: "a" }, { userIds: ["u1"] }),
    ];
    expect(noticesFromEntry({ at: "2026-12-10T02:00:00.000Z" }, notices).map((n) => n.id)).toEqual(["a"]);
  });
});

describe("closing an appeal", () => {
  it("asks why, and offers to withdraw the alerts when it was sent by mistake", () => {
    const onConfirm = vi.fn();
    render(<CloseAppealDialog onConfirm={onConfirm} onCancel={() => {}} />);
    const close = screen.getByRole("button", { name: "Close appeal" });
    expect(close).toBeDisabled();
    fireEvent.click(screen.getByLabelText("Sent by mistake"));
    expect(screen.getByText(/withdraw the alerts/)).toBeInTheDocument();
    fireEvent.click(close);
    expect(onConfirm).toHaveBeenCalledWith("mistake", "");
  });

  it("needs a note when the reason is Other", () => {
    render(<CloseAppealDialog onConfirm={() => {}} onCancel={() => {}} />);
    fireEvent.click(screen.getByLabelText("Other"));
    expect(screen.getByRole("button", { name: "Close appeal" })).toBeDisabled();
  });
});
