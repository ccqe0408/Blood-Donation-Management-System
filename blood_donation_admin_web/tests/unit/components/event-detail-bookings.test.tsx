import { describe, it, expect, vi } from "vitest";
import { fireEvent, render, screen } from "@testing-library/react";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { EventDetailClient } from "@/components/events/event-detail-client";
import type { EventRecord } from "@/lib/data/events";
import { checkInFromDoc } from "@/lib/data/on-site";
import { cancelDeferral, deferralFromDoc } from "@/lib/data/deferrals";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");
vi.mock("@/lib/hooks/use-firestore-doc");
vi.mock("@/lib/hooks/use-firestore-query");
vi.mock("@/lib/data/deferrals", async (importOriginal) => ({
  ...(await importOriginal<typeof import("@/lib/data/deferrals")>()),
  cancelDeferral: vi.fn(async () => {}),
}));
vi.mock("@/lib/auth/session", () => ({ useRequireAdmin: () => ({ id: "a1", role: "admin" }) }));
vi.mock("@/components/events/event-map", () => ({ EventMap: () => null }));
// The owner picker reads the admins list; it has its own tests.
vi.mock("@/components/ui/owner-field", () => ({ OwnerField: () => null }));
// The notices card loads its own data; it has its own tests.
vi.mock("@/components/notices/notices-sent-card", () => ({ NoticesSentCard: () => null }));
vi.mock("next/navigation", () => ({ useRouter: () => ({ push: vi.fn() }), useSearchParams: () => new URLSearchParams() }));

const event: EventRecord = {
  id: "e1", name: "Campus Drive", organizer: "Hospital", description: "", location: { lat: 1.5, lng: 103.7 },
  locationName: "Hall", address: "Skudai", state: "", city: "", postcode: "", startTime: "2099-11-01T01:00:00.000Z", endTime: "2099-11-01T05:00:00.000Z",
  maxCapacity: 80, currentBookings: 2, status: "upcoming", createdBy: "a1", ownerId: "a1",
};
const ts = (iso: string) => ({ toDate: () => new Date(iso) });
const result = <T,>(data: T[]) => ({ data, loading: false, error: null });
const donors = result([
  ["u1", { fullName: "Ali", bloodNo: "BD-000001" }],
  ["u2", { fullName: "Siti", bloodNo: "BD-000002" }],
  ["u3", { fullName: "Mei", bloodNo: "BD-000003" }],
  ["u4", { fullName: "Raj", bloodNo: "BD-000004" }],
]);

/** Call order in the page: all events (for the number), bookings, donation records, users, check-ins, deferrals. */
function mockQueries(q: { bookings: unknown[]; records: unknown[]; checkIns?: unknown[]; deferrals?: unknown[] }) {
  vi.mocked(useFirestoreQuery).mockReset();
  vi.mocked(useFirestoreQuery)
    .mockReturnValueOnce(result([]))
    .mockReturnValueOnce(result(q.bookings))
    .mockReturnValueOnce(result(q.records))
    .mockReturnValueOnce(donors)
    .mockReturnValueOnce(result(q.checkIns ?? []))
    .mockReturnValueOnce(result(q.deferrals ?? []));
}

describe("EventDetailClient bookings and donations", () => {
  it("lists who booked and what was donated at the event", () => {
    vi.mocked(useFirestoreDoc).mockReturnValue({ data: event, exists: true, loading: false, error: null });
    mockQueries({
      bookings: [
        { id: "u1_e1", data: { userId: "u1", eventId: "e1", status: "booked", bookedAt: ts("2026-10-20T00:00:00Z") } },
        { id: "u2_e1", data: { userId: "u2", eventId: "e1", status: "cancelled", bookedAt: ts("2026-10-21T00:00:00Z") } },
      ],
      records: [
        { id: "d1", data: { userId: "u1", eventId: "e1", bloodType: "O+", volumeMl: 450, donationDate: ts("2026-11-01T02:00:00Z") } },
        { id: "d2", data: { userId: "u2", eventId: "e1", bloodType: "A+", volumeMl: 450, donationDate: ts("2026-11-01T03:00:00Z"), status: "cancelled" } },
      ],
    });

    render(<EventDetailClient id="e1" />);

    expect(screen.getByRole("heading", { name: "Bookings 1" })).toBeInTheDocument();
    expect(screen.getAllByText("Ali").length).toBeGreaterThan(0);
    expect(screen.getByText("1 cancelled booking not shown")).toBeInTheDocument();
    expect(screen.getByRole("heading", { name: "Donations recorded 1 · 450 ml" })).toBeInTheDocument();
  });
});

describe("EventDetailClient on site", () => {
  it("counts arrivals, donations, deferrals and no-shows as the admin app does", () => {
    const ended = { ...event, startTime: "2026-09-01T01:00:00.000Z", endTime: "2026-09-01T05:00:00.000Z" };
    vi.mocked(useFirestoreDoc).mockReturnValue({ data: ended, exists: true, loading: false, error: null });
    const booking = (uid: string) => ({ id: `${uid}_e1`, data: { userId: uid, status: "booked", bookedAt: ts("2026-08-20T00:00:00Z") } });
    mockQueries({
      bookings: [booking("u1"), booking("u2"), booking("u3")],
      records: [{ id: "d1", data: { userId: "u1", eventId: "e1", bloodType: "O+", volumeMl: 450, donationDate: ts("2026-09-01T02:00:00Z") } }],
      checkIns: [
        checkInFromDoc({ userId: "u1", checkedInAt: ts("2026-09-01T01:10:00Z"), booked: true }),
        checkInFromDoc({ userId: "u4", checkedInAt: ts("2026-09-01T01:20:00Z"), booked: false }), // walk-in, still waiting
      ],
      deferrals: [deferralFromDoc("f1", { userId: "u2", eventId: "e1", reason: "low_haemoglobin", status: "active", deferredUntil: ts("2026-10-01T00:00:00Z") })],
    });

    render(<EventDetailClient id="e1" />);

    expect(screen.getByText("How the event went")).toBeInTheDocument();
    expect(screen.getByText("1 booked donor did not come")).toBeInTheDocument();
    expect(screen.getByText("Waiting (1)")).toBeInTheDocument();
    expect(screen.getByText("Deferred (1)")).toBeInTheDocument();
    expect(screen.getByText(/Low haemoglobin · until/)).toBeInTheDocument();
    // Each booked donor's outcome.
    expect(screen.getAllByText("Donated")).toHaveLength(2); // the count and the booking badge
    expect(screen.getAllByText("Deferred")).toHaveLength(2);
    expect(screen.getByText("Did not come")).toBeInTheDocument();
    // A finished event is a record: it can no longer be edited or cancelled.
    expect(screen.queryByRole("button", { name: "Cancel Event" })).not.toBeInTheDocument();
    expect(screen.queryByRole("link", { name: "Edit" })).not.toBeInTheDocument();
  });

  it("hides the on-site card before an event starts and nobody has arrived", () => {
    vi.mocked(useFirestoreDoc).mockReturnValue({ data: event, exists: true, loading: false, error: null });
    mockQueries({ bookings: [], records: [] });

    render(<EventDetailClient id="e1" />);

    expect(screen.queryByText("On site")).not.toBeInTheDocument();
  });

  it("cancels a deferral entered by mistake from the event page", () => {
    vi.mocked(useFirestoreDoc).mockReturnValue({ data: { ...event, startTime: "2026-09-01T01:00:00.000Z", endTime: "2026-09-01T05:00:00.000Z" }, exists: true, loading: false, error: null });
    const deferral = deferralFromDoc("f1", { userId: "u2", eventId: "e1", reason: "unwell", recordedBy: "a1", status: "active", deferredUntil: ts("2099-10-01T00:00:00Z") });
    // Every render asks for all events, bookings, records, users, check-ins and deferrals in turn.
    let call = 0;
    vi.mocked(useFirestoreQuery).mockReset().mockImplementation((() =>
      [result([]), result([]), result([]), donors, result([]), result([deferral])][call++ % 6]) as never);

    render(<EventDetailClient id="e1" />);
    fireEvent.click(screen.getByRole("button", { name: "Cancel" }));
    expect(screen.getByText(/Siti can then book and donate again/)).toBeInTheDocument();
    fireEvent.click(screen.getByRole("button", { name: "Cancel deferral" }));

    expect(cancelDeferral).toHaveBeenCalledWith(expect.objectContaining({ id: "f1" }), "a1");
  });

  it("has no cancel button on a deferral someone else recorded", () => {
    vi.mocked(useFirestoreDoc).mockReturnValue({ data: { ...event, startTime: "2026-09-01T01:00:00.000Z", endTime: "2026-09-01T05:00:00.000Z" }, exists: true, loading: false, error: null });
    const deferral = deferralFromDoc("f1", { userId: "u2", eventId: "e1", reason: "unwell", recordedBy: "a2", status: "active", deferredUntil: ts("2099-10-01T00:00:00Z") });
    let call = 0;
    vi.mocked(useFirestoreQuery).mockReset().mockImplementation((() =>
      [result([]), result([]), result([]), donors, result([]), result([deferral])][call++ % 6]) as never);

    render(<EventDetailClient id="e1" />);
    expect(screen.queryByRole("button", { name: "Cancel" })).not.toBeInTheDocument();
    expect(screen.getByText(/Only whoever recorded a deferral, or a super admin/)).toBeInTheDocument();
  });
});
