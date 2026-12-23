import { describe, it, expect, vi } from "vitest";
import { fireEvent, render, screen } from "@testing-library/react";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { DonationDetailDialog } from "@/components/donations/donation-detail-dialog";
import { cancelDonation, donationFromDoc, recordChangeFromDoc } from "@/lib/data/donations";

vi.mock("@/lib/firebase/client", () => ({ firestore: {} }));
vi.mock("firebase/firestore");
vi.mock("@/lib/hooks/use-firestore-query");
vi.mock("@/lib/data/donations", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/lib/data/donations")>()),
  cancelDonation: vi.fn(async () => {}),
}));

const ts = (iso: string) => ({ toDate: () => new Date(iso) });
const record = donationFromDoc("d1", {
  userId: "u1", eventId: "e1", eventName: "Campus Drive", bloodType: "B+", volumeMl: 450, donationDate: ts("2026-11-01T02:00:00Z"),
  recordedBy: "a1", eligibilityIssue: "Deferred until 1 Dec 2026: Low haemoglobin.", overrideReason: "Re-tested at 12.8",
}, new Map([["u1", { fullName: "Ali", bloodNo: "BD-000001" }]]));
const admins = new Map([["a1", "Siti"], ["a2", "Raj"]]);

function renderDialog() {
  return render(
    <DonationDetailDialog record={record} recordedByName="Siti" adminNames={admins} adminId="a2" canEdit onClose={() => {}} />,
  );
}

describe("DonationDetailDialog", () => {
  it("shows the eligibility override and the record's history", () => {
    vi.mocked(useFirestoreQuery).mockReturnValue({
      data: [
        recordChangeFromDoc("h2", { action: "edited", by: "a2", at: ts("2026-11-02T03:00:00Z"), reason: "Lab result", changes: { bloodType: { from: "A+", to: "B+" } } }),
        recordChangeFromDoc("h1", { action: "created", by: "a1", at: ts("2026-11-01T02:00:00Z"), reason: "Re-tested at 12.8" }),
      ],
      loading: false, error: null,
    });
    renderDialog();
    expect(screen.getByText("Recorded despite an eligibility warning")).toBeInTheDocument();
    expect(screen.getByText("Deferred until 1 Dec 2026: Low haemoglobin.")).toBeInTheDocument();
    expect(screen.getByText("Blood type A+ → B+")).toBeInTheDocument();
    expect(screen.getByText("Reason: Lab result")).toBeInTheDocument();
    expect(screen.getByText("Override: Re-tested at 12.8")).toBeInTheDocument();
  });

  it("says when an older record has no history", () => {
    vi.mocked(useFirestoreQuery).mockReturnValue({ data: [], loading: false, error: null });
    renderDialog();
    expect(screen.getByText("No history kept for this record.")).toBeInTheDocument();
  });

  it("cancels a record only with a reason", () => {
    vi.mocked(useFirestoreQuery).mockReturnValue({ data: [], loading: false, error: null });
    renderDialog();
    fireEvent.click(screen.getByRole("button", { name: "Cancel record" }));
    fireEvent.click(screen.getByRole("button", { name: "Cancel record" }));
    expect(screen.getByRole("alert")).toHaveTextContent("1 field needs changing.");
    expect(screen.getByText("Say why the record is being cancelled.")).toBeInTheDocument();
    expect(screen.getByLabelText("Reason for cancelling")).toHaveAttribute("aria-invalid", "true");
    expect(cancelDonation).not.toHaveBeenCalled();

    fireEvent.change(screen.getByLabelText("Reason for cancelling"), { target: { value: "Recorded for the wrong donor" } });
    fireEvent.click(screen.getByRole("button", { name: "Cancel record" }));
    expect(cancelDonation).toHaveBeenCalledWith(record, { reason: "Recorded for the wrong donor", adminId: "a2" });
  });
});
