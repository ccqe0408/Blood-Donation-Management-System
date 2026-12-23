import { describe, it, expect, vi } from "vitest";
import { render, screen, within } from "@testing-library/react";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { TodayEventsSection } from "@/components/dashboard/today-events-section";
import { eventFromDoc } from "@/lib/data/events";
import { checkInFromDoc } from "@/lib/data/on-site";
import { donationFromDoc } from "@/lib/data/donations";
import { deferralFromDoc } from "@/lib/data/deferrals";

vi.mock("@/lib/firebase/client", () => ({ firestore: {} }));
vi.mock("firebase/firestore");
vi.mock("@/lib/hooks/use-firestore-query");

const result = <T,>(data: T[]) => ({ data, loading: false, error: null });
const hoursFromNow = (h: number) => ({ toDate: () => new Date(Date.now() + h * 3600_000) });

/** Call order in the section: events, bookings, check-ins, donation records, deferrals. */
function mockQueries(q: { events: unknown[]; bookings?: unknown[]; checkIns?: unknown[]; records?: unknown[]; deferrals?: unknown[] }) {
  let call = 0;
  vi.mocked(useFirestoreQuery).mockReset().mockImplementation((() => {
    const which = call++ % 5;
    return result([q.events, q.bookings ?? [], q.checkIns ?? [], q.records ?? [], q.deferrals ?? []][which]);
  }) as never);
}

describe("TodayEventsSection", () => {
  it("shows what is happening at each of today's events", () => {
    const drive = eventFromDoc("e1", {
      name: "Campus Drive", locationName: "Hall", maxCapacity: 50, status: "upcoming",
      startTime: hoursFromNow(-1), endTime: hoursFromNow(1),
    });
    const booked = (userId: string) => ({ userId, eventId: "e1", status: "booked" });
    mockQueries({
      events: [drive],
      bookings: [booked("u1"), booked("u2"), booked("u3")],
      checkIns: [checkInFromDoc({ userId: "u1", eventId: "e1" }), checkInFromDoc({ userId: "u2", eventId: "e1" }), checkInFromDoc({ userId: "u9", eventId: "e1" })],
      records: [donationFromDoc("d1", { userId: "u1", eventId: "e1", bloodType: "O+", volumeMl: 450 }, new Map())],
      deferrals: [deferralFromDoc("f1", { userId: "u2", eventId: "e1", reason: "unwell", status: "active" })],
    });

    render(<TodayEventsSection />);

    expect(screen.getByText("Campus Drive")).toBeInTheDocument();
    expect(screen.getByText("On now")).toBeInTheDocument();
    // Columns: event, status, booked, arrived, waiting, donated, deferred.
    const cells = within(screen.getByText("Campus Drive").closest("tr")!).getAllByRole("cell");
    expect(cells[2]).toHaveTextContent("3 / 50");
    expect(cells[3]).toHaveTextContent("3");
    expect(cells[4]).toHaveTextContent("1");
    expect(cells[5]).toHaveTextContent("1");
    expect(cells[6]).toHaveTextContent("1");
    expect(screen.getByRole("link", { name: "Campus Drive" })).toHaveAttribute("href", "/events/view?id=e1");
    // Each count explains itself when the pointer rests on its title.
    expect(screen.getByRole("columnheader", { name: /^Waiting/ })).toHaveAttribute("title", "Checked in, but not yet donated or deferred: in the queue now.");
    expect(screen.getByRole("columnheader", { name: /^Arrived/ })).toHaveAccessibleName(/walk-ins/);
  });

  it("names the next event on a day without events, and lists the next 7 days with bookings", () => {
    const later = (id: string, name: string, h: number, booked: number, capacity: number | null) => eventFromDoc(id, {
      name, locationName: "Hall", maxCapacity: capacity, currentBookings: booked, status: "upcoming",
      startTime: hoursFromNow(h), endTime: hoursFromNow(h + 6),
    });
    mockQueries({ events: [
      later("e2", "Mall Drive", 48, 5, 50),
      later("e3", "Office Drive", 60, 30, 50),
      later("e4", "Open Day", 100, 7, null),
      later("e5", "Far Away Drive", 24 * 12, 0, 50),
    ] });

    render(<TodayEventsSection />);

    expect(screen.getByText(/No events today/)).toHaveTextContent("Next: Mall Drive");
    const rows = screen.getAllByRole("listitem");
    expect(rows.map((r) => r.textContent)).toEqual([
      expect.stringContaining("Mall Drive"), expect.stringContaining("Office Drive"), expect.stringContaining("Open Day"),
    ]);
    // Within 3 days and under 30% booked.
    expect(rows[0]).toHaveTextContent("Low bookings");
    expect(rows[0]).toHaveTextContent("5 / 50 booked");
    expect(rows[1]).not.toHaveTextContent("Low bookings");
    expect(rows[2]).toHaveTextContent("7 booked · no limit");
  });

  it("says when nothing is planned", () => {
    mockQueries({ events: [] });
    render(<TodayEventsSection />);
    expect(screen.getByText(/No events today/)).toHaveTextContent("None planned yet.");
    expect(screen.getByText("No events in the next 7 days.")).toBeInTheDocument();
  });
});
