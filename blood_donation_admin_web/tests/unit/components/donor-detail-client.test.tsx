import { describe, it, expect, vi } from "vitest";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { applyLabBloodTypes, setDonorActive } from "@/lib/data/donor-actions";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { DonorDetailClient } from "@/components/donors/donor-detail-client";
import { cancelDeferral } from "@/lib/data/deferrals";
import { donorFromDoc } from "@/lib/data/donors";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");
vi.mock("@/lib/hooks/use-firestore-doc");
vi.mock("@/lib/hooks/use-firestore-query");
vi.mock("next/navigation", () => ({ useSearchParams: () => new URLSearchParams() }));
vi.mock("@/lib/auth/session", () => ({ useRequireAdmin: () => ({ id: "a1", role: "admin" }) }));
// The dialog has its own tests; here it only needs to say which record it opened.
vi.mock("@/components/donations/donation-detail-dialog", () => ({
  DonationDetailDialog: ({ record, canEdit }: { record: { id: string }; canEdit: boolean }) => <div role="dialog">Record {record.id}{canEdit ? " (editable)" : ""}</div>,
}));
vi.mock("@/lib/data/donor-actions", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/lib/data/donor-actions")>()),
  applyLabBloodTypes: vi.fn(async () => 1),
  setDonorActive: vi.fn(async () => {}),
}));
vi.mock("@/lib/data/deferrals", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/lib/data/deferrals")>()),
  cancelDeferral: vi.fn(async () => {}),
}));

const ts = (iso: string) => ({ toDate: () => new Date(iso) });
const ali = donorFromDoc("u1", { fullName: "Ali", bloodNo: "BD1", bloodType: "O+", icPassport: "990101145678" });
const result = <T,>(data: T[]) => ({ data, loading: false, error: null });

/**
 * The page reads the donor (and, once a donation is opened, its appeal) as
 * documents, and on every render queries the activity log entries about the
 * donor, donation records, deferrals and admins, in that order.
 */
function mockPage(page: { donor?: object | null; log?: unknown[]; records?: unknown[]; deferrals?: unknown[]; admins?: unknown[] }) {
  const donor = page.donor === undefined ? ali : page.donor;
  vi.mocked(useFirestoreDoc).mockReset().mockImplementation(((ref: unknown) => (ref === null || !donor
    ? { data: null, exists: false, loading: false, error: null }
    : { data: donor, exists: true, loading: false, error: null })) as never);
  let call = 0;
  vi.mocked(useFirestoreQuery).mockReset().mockImplementation((() =>
    result([page.log ?? [], page.records ?? [], page.deferrals ?? [], page.admins ?? []][call++ % 4])) as never);
}

describe("DonorDetailClient", () => {
  it("says the donor was not found for an unknown id", () => {
    mockPage({ donor: null });
    render(<DonorDetailClient id="nope" />);
    expect(screen.getByText("Donor not found")).toBeInTheDocument();
  });

  it("shows a deferral that still applies, and the deferral history", () => {
    mockPage({
      deferrals: [
        { id: "d1", reason: "Low haemoglobin", notes: "Hb 11.8", deferredUntil: "2099-01-15T00:00:00.000Z", createdAt: "2026-11-01T00:00:00.000Z", status: "active" },
        { id: "d2", reason: "On medication", notes: null, deferredUntil: null, createdAt: "2026-10-01T00:00:00.000Z", status: "cancelled" },
      ],
    });
    render(<DonorDetailClient id="u1" />);
    expect(screen.getByText(/Deferred until 15 Jan 2099: Low haemoglobin./)).toBeInTheDocument();
    expect(screen.getByText("On medication (cancelled)")).toBeInTheDocument();
    expect(screen.getByText("Permanent")).toBeInTheDocument();
  });

  it("hides the IC number until staff ask to see it", () => {
    mockPage({});
    render(<DonorDetailClient id="u1" />);
    expect(screen.getByText("******-**-5678")).toBeInTheDocument();
    expect(screen.queryByText("990101-14-5678")).not.toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "Show" }));
    expect(screen.getByText("990101-14-5678")).toBeInTheDocument();
  });

  it("says a donor with nothing against them can donate now", () => {
    mockPage({});
    render(<DonorDetailClient id="u1" />);
    expect(screen.getByText("Can donate")).toBeInTheDocument();
  });

  it("says whether the blood type was confirmed by a lab and whether the donor agreed to the privacy notice", () => {
    mockPage({ admins: [["a2", "Siti"]] });
    render(<DonorDetailClient id="u1" />);
    expect(screen.getByText(/Self-reported/)).toBeInTheDocument();
    expect(screen.getByText("Not yet agreed")).toBeInTheDocument();

    mockPage({
      donor: donorFromDoc("u1", {
        fullName: "Ali", bloodType: "O+", bloodTypeConfirmed: true, bloodTypeConfirmedAt: ts("2026-11-03T02:00:00Z"), bloodTypeConfirmedBy: "a2",
        privacyConsentVersion: "2026-12-21", privacyConsentAt: ts("2026-11-11T02:00:00Z"),
      }),
      admins: [["a2", "Siti"]],
    });
    render(<DonorDetailClient id="u1" />);
    expect(screen.getByText(/Lab confirmed ✓/)).toBeInTheDocument();
    expect(screen.getByText("3 Nov 2026 by Siti")).toBeInTheDocument();
    expect(screen.getByText("Agreed 11 Nov 2026")).toBeInTheDocument();
  });

  it("says a donor agreed only to an earlier privacy notice", () => {
    mockPage({ donor: donorFromDoc("u1", { fullName: "Ali", privacyConsentVersion: "2026-11-09", privacyConsentAt: ts("2026-11-09T02:00:00Z") }) });
    render(<DonorDetailClient id="u1" />);
    expect(screen.getByText("Agreed to an older notice 9 Nov 2026")).toBeInTheDocument();
  });

  it("says when a recovering donor can donate again", () => {
    mockPage({
      records: [{ id: "r1", data: { userId: "u1", eventId: "e1", eventName: "Drive", bloodType: "O+", volumeMl: 450, donationDate: ts("2099-01-01T02:00:00Z"), nextEligibleDate: ts("2099-04-01T02:00:00Z") } }],
    });
    render(<DonorDetailClient id="u1" />);
    expect(screen.getByText(/can donate again from 1 Apr 2099/)).toBeInTheDocument();
  });

  it("opens a donation from the history with its details", () => {
    mockPage({
      records: [{ id: "r1", data: { userId: "u1", eventId: "e1", eventName: "Campus Drive", bloodType: "O+", volumeMl: 450, donationDate: ts("2026-10-01T02:00:00Z"), recordedBy: "a1" } }],
    });
    render(<DonorDetailClient id="u1" />);
    fireEvent.click(screen.getByRole("button", { name: /Campus Drive/ }));
    // Recorded by this admin, so they may correct it.
    expect(screen.getByRole("dialog")).toHaveTextContent("Record r1 (editable)");
  });

  it("cancels a deferral entered by mistake after asking", () => {
    mockPage({
      deferrals: [{ id: "f1", userId: "u1", reason: "Low haemoglobin", notes: null, deferredUntil: "2099-01-15T00:00:00.000Z", createdAt: "2026-11-01T00:00:00.000Z", recordedBy: "a1", status: "active" }],
    });
    render(<DonorDetailClient id="u1" />);
    expect(screen.queryByText(/Only whoever recorded this deferral/)).not.toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "Cancel" }));
    fireEvent.click(screen.getByRole("button", { name: "Cancel deferral" }));
    expect(cancelDeferral).toHaveBeenCalledWith(expect.objectContaining({ id: "f1" }), "a1", "Ali");
  });

  it("leaves a deferral someone else recorded to them or a super admin", () => {
    mockPage({
      deferrals: [{ id: "f1", userId: "u1", reason: "Low haemoglobin", notes: null, deferredUntil: "2099-01-15T00:00:00.000Z", createdAt: "2026-11-01T00:00:00.000Z", recordedBy: "a2", status: "active" }],
    });
    render(<DonorDetailClient id="u1" />);
    expect(screen.queryByRole("button", { name: "Cancel" })).not.toBeInTheDocument();
    expect(screen.getByText("Only whoever recorded this deferral, or a super admin, can cancel it.")).toBeInTheDocument();
  });

  it("enters a lab blood type that differs from the donor's, warning what changes", async () => {
    mockPage({});
    render(<DonorDetailClient id="u1" />);
    fireEvent.click(screen.getByRole("button", { name: /Enter lab blood type/ }));
    fireEvent.change(screen.getByLabelText("Lab blood type"), { target: { value: "A+" } });
    expect(screen.getByText(/O\+ → A\+/)).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "Save lab result" }));
    await waitFor(() => expect(applyLabBloodTypes).toHaveBeenCalledWith(
      [expect.objectContaining({ bloodType: "A+", kind: "confirm" })], { adminId: "a1", reason: "" },
    ));
  });

  it("needs a reason to correct a confirmed blood type", async () => {
    mockPage({ donor: donorFromDoc("u1", { fullName: "Ali", bloodNo: "BD1", bloodType: "O+", bloodTypeConfirmed: true, bloodTypeConfirmedBy: "a2" }) });
    render(<DonorDetailClient id="u1" />);
    fireEvent.click(screen.getByRole("button", { name: /Correct lab blood type/ }));
    fireEvent.change(screen.getByLabelText("Lab blood type"), { target: { value: "B+" } });
    const save = screen.getByRole("button", { name: "Save correction" });
    expect(save).toBeDisabled();
    fireEvent.change(screen.getByRole("textbox"), { target: { value: "Entered for the wrong donor" } });
    fireEvent.click(save);
    await waitFor(() => expect(applyLabBloodTypes).toHaveBeenCalledWith(
      [expect.objectContaining({ bloodType: "B+", kind: "correct" })], { adminId: "a1", reason: "Entered for the wrong donor" },
    ));
  });

  it("deactivates an account with a reason and shows the staff change history", async () => {
    mockPage({ log: [{ id: "l1", actorId: "a2", action: "donor.blood_type_confirm", targetId: "u1", before: { bloodType: "O+" }, after: { bloodType: "A+" }, reason: "Lab report", at: "2026-12-12T02:00:00.000Z" }], admins: [["a2", "Siti"]] });
    render(<DonorDetailClient id="u1" />);
    expect(screen.getByText("Entered lab blood type · O+ → A+")).toBeInTheDocument();
    expect(screen.getByText(/Siti · Lab report/)).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: /Deactivate account/ }));
    fireEvent.change(screen.getByRole("textbox"), { target: { value: "Duplicate account" } });
    fireEvent.click(screen.getByRole("button", { name: "Deactivate" }));
    await waitFor(() => expect(setDonorActive).toHaveBeenCalledWith(expect.objectContaining({ id: "u1" }), false, { adminId: "a1", reason: "Duplicate account" }));
  });

  it("offers a call and a WhatsApp chat for the donor's number", () => {
    mockPage({ donor: donorFromDoc("u1", { fullName: "Ali", mobile: "012-345 6789" }) });
    render(<DonorDetailClient id="u1" />);
    expect(screen.getByRole("link", { name: "Call" })).toHaveAttribute("href", "tel:+60123456789");
    expect(screen.getByRole("link", { name: "WhatsApp" })).toHaveAttribute("href", "https://wa.me/60123456789");
  });
});
