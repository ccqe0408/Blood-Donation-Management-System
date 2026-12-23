import { describe, it, expect, vi, beforeEach } from "vitest";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { DonorReportPanel } from "@/components/donations/donor-report-panel";
import { advanceReport, reportFromDoc } from "@/lib/data/donation-reports";
import { donationFromDoc } from "@/lib/data/donations";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";

vi.mock("@/lib/firebase/client", () => ({ firestore: {} }));
vi.mock("firebase/firestore");
vi.mock("@/lib/hooks/use-firestore-doc");
vi.mock("@/lib/data/donation-reports", async (orig) => ({ ...(await orig<object>()), advanceReport: vi.fn(async () => {}) }));

const ts = (iso: string) => ({ toDate: () => new Date(iso) });
const record = (extra = {}) => donationFromDoc("d1", { userId: "u1", eventName: "Drive", donationDate: ts("2026-12-01T02:00:00Z"), ...extra }, new Map());
const show = (status: string, rec = record()) => {
  const data = reportFromDoc("d1", {
    status, submittedAt: ts("2026-12-17T02:00:00Z"), dueAt: ts("2099-12-22T15:59:59Z"),
    log: [{ kind: "submitted", text: "Wrong volume", at: ts("2026-12-17T02:00:00Z") }],
  });
  vi.mocked(useFirestoreDoc).mockReturnValue({ data, exists: true, loading: false, error: null });
  return render(<DonorReportPanel record={rec} adminId="a1" canEdit />);
};
beforeEach(() => vi.mocked(advanceReport).mockClear());

describe("DonorReportPanel", () => {
  it("shows nothing when the donor reported nothing", () => {
    vi.mocked(useFirestoreDoc).mockReturnValue({ data: null, exists: false, loading: false, error: null });
    const { container } = render(<DonorReportPanel record={record()} adminId="a1" canEdit />);
    expect(container).toBeEmptyDOMElement();
  });

  it("answers that the record is right, and keeps Corrected off until the record changes", async () => {
    show("submitted");
    expect(screen.getByText("Wrong volume")).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "Reply to donor" }));
    expect(screen.getByRole("radio", { name: /^Corrected/ })).toBeDisabled();
    const send = screen.getByRole("button", { name: "Send reply and close" });
    fireEvent.click(screen.getByRole("radio", { name: "Checked, record is right" }));
    expect(send).toBeDisabled();
    fireEvent.change(screen.getByLabelText("Reply to the donor"), { target: { value: "The bag says 450 ml." } });
    fireEvent.click(send);
    await waitFor(() => expect(advanceReport).toHaveBeenCalledWith(expect.anything(), { kind: "resolved", outcome: "confirmed", reply: "The bag says 450 ml." }, "a1"));
  });

  it("offers Corrected once the record was edited after the report", () => {
    show("processing", record({ updatedAt: ts("2026-12-18T00:00:00Z") }));
    expect(screen.queryByRole("button", { name: "Start on it" })).not.toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "Reply to donor" }));
    expect(screen.getByRole("radio", { name: "Corrected" })).toBeEnabled();
  });

  it("has no buttons once answered", () => {
    show("resolved");
    expect(screen.getByText("Resolved")).toBeInTheDocument();
    expect(screen.queryByRole("button")).not.toBeInTheDocument();
  });
});
