"use client";
import { useMemo } from "react";
import Link from "next/link";
import { collection, query, where, Timestamp } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { derivedStatus, eventFromDoc, lowBookings, type EventRecord } from "@/lib/data/events";
import { formatDate, formatTime } from "@/lib/utils/format";
import { cn } from "@/lib/utils/cn";
import { donationFromDoc } from "@/lib/data/donations";
import { deferralFromDoc } from "@/lib/data/deferrals";
import { checkInFromDoc } from "@/lib/data/on-site";
import { malaysiaDayBounds } from "@/lib/data/event-schedule";
import { eventOutcomes } from "@/lib/data/reports";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { table } from "@/components/ui/page-header";

/** What each count means, shown when the pointer rests on the column title. */
const COLUMN_HINTS = {
  Booked: "Donors who booked a place for this event.",
  Arrived: "Donors checked in on site: those who booked plus walk-ins.",
  Waiting: "Checked in, but not yet donated or deferred: in the queue now.",
  Donated: "Donations recorded at this event.",
  Deferred: "Donors who could not give today (deferred) after checking in.",
} as const;

function HintTh({ label, className }: { label: keyof typeof COLUMN_HINTS; className: string }) {
  return (
    <th className={className} title={COLUMN_HINTS[label]}>
      <span className="cursor-help underline decoration-dotted decoration-muted-foreground/60 underline-offset-4">{label}</span>
      <span className="sr-only">: {COLUMN_HINTS[label]}</span>
    </th>
  );
}

const STATUS_LABEL = { upcoming: "Later today", ongoing: "On now", completed: "Finished", cancelled: "Cancelled", voided: "Voided" } as const;

const WEEK_MS = 7 * 86_400_000;

/** One event in the next 7 days, with how full it is. */
function UpcomingRow({ e }: { e: EventRecord }) {
  const low = lowBookings(e);
  const pct = e.maxCapacity ? Math.min(100, Math.round((e.currentBookings / e.maxCapacity) * 100)) : 0;
  return (
    <li className={cn("group relative grid grid-cols-[minmax(0,1fr)_auto] items-center gap-x-4 gap-y-1 px-5 py-3 hover:bg-background sm:grid-cols-[minmax(0,1fr)_14rem]", low && "bg-[#FFF7EC]")}>
      <div className="min-w-0">
        <Link href={`/events/view?id=${e.id}`} className={table.rowLink}>{e.name}</Link>
        <p className="truncate text-xs text-muted-foreground">{formatDate(e.startTime)}, {formatTime(e.startTime)} · {e.locationName}</p>
      </div>
      <div className="space-y-1">
        <p className="flex items-center justify-end gap-2 text-xs">
          {low && <span className="rounded border border-[#EBCB9F] px-1.5 font-semibold leading-[18px] text-wait">Low bookings</span>}
          <span className={low ? "font-medium text-wait" : "text-muted-foreground"}>
            {e.maxCapacity ? `${e.currentBookings} / ${e.maxCapacity} booked` : `${e.currentBookings} booked · no limit`}
          </span>
        </p>
        {e.maxCapacity ? (
          <div className="h-1.5 overflow-hidden rounded-full bg-secondary" aria-hidden>
            <div className={cn("h-full rounded-full", low ? "bg-wait" : "bg-foreground/70")} style={{ width: `${pct}%` }} />
          </div>
        ) : null}
      </div>
    </li>
  );
}

/**
 * Today's events (Malaysia time) with what is happening on site, live: the
 * desk's view of the check-ins, donations and deferrals the admin app records
 * there. Below, the next 7 days with how full each event is, so a drive that
 * needs promoting stands out.
 */
export function TodayEventsSection() {
  const { dayStart, dayEnd } = useMemo(() => malaysiaDayBounds(new Date().toISOString()), []);
  const eventsQuery = useMemo(
    () => query(
      collection(firestore, "events"),
      where("startTime", ">=", Timestamp.fromDate(dayStart)),
    ),
    [dayStart],
  );
  const events = useFirestoreQuery(eventsQuery, (d) => eventFromDoc(d.id, d.data()));
  const planned = useMemo(
    () => events.data.filter((e) => e.status !== "cancelled").sort((a, b) => a.startTime.localeCompare(b.startTime)),
    [events.data],
  );
  const today = useMemo(() => planned.filter((e) => new Date(e.startTime) < dayEnd), [planned, dayEnd]);
  const later = useMemo(() => planned.filter((e) => new Date(e.startTime) >= dayEnd), [planned, dayEnd]);
  const week = useMemo(() => later.filter((e) => new Date(e.startTime).getTime() < dayEnd.getTime() + WEEK_MS), [later, dayEnd]);
  const next = later[0];
  // A key that only changes when the set of events does, so the queries below are not rebuilt on every snapshot.
  const idsKey = today.map((e) => e.id).join(",");
  const byEvent = useMemo(() => {
    const ids = idsKey ? idsKey.split(",").slice(0, 30) : [];
    return (name: string) => (ids.length ? query(collection(firestore, name), where("eventId", "in", ids)) : null);
  }, [idsKey]);
  const bookingsQuery = useMemo(() => byEvent("bookings"), [byEvent]);
  const checkInsQuery = useMemo(() => byEvent("checkIns"), [byEvent]);
  const recordsQuery = useMemo(() => byEvent("donationRecords"), [byEvent]);
  const deferralsQuery = useMemo(() => byEvent("deferrals"), [byEvent]);
  const bookings = useFirestoreQuery(bookingsQuery, (d) => ({
    userId: (d.data().userId as string) ?? "", eventId: (d.data().eventId as string) ?? "", status: (d.data().status as string) ?? "",
  }));
  const checkIns = useFirestoreQuery(checkInsQuery, (d) => checkInFromDoc(d.data()));
  const records = useFirestoreQuery(recordsQuery, (d) => donationFromDoc(d.id, d.data(), new Map()));
  const deferrals = useFirestoreQuery(deferralsQuery, (d) => deferralFromDoc(d.id, d.data()));

  const outcomes = useMemo(
    () => eventOutcomes(today, { bookings: bookings.data, checkIns: checkIns.data, records: records.data, deferrals: deferrals.data }),
    [today, bookings.data, checkIns.data, records.data, deferrals.data],
  );

  if (events.loading) return null;

  return (
    <Card>
      <CardHeader className="flex flex-row items-center justify-between space-y-0 pb-3">
        <div className="space-y-1">
          <CardTitle className="text-base">{"Today's events"}</CardTitle>
          {today.length > 0 && <p className="text-sm text-muted-foreground">Staff on site check donors in, record donations and deferrals in the admin app; these figures update live.</p>}
        </div>
        <Link href="/events" className="shrink-0 text-xs font-medium underline underline-offset-4 decoration-foreground/30 hover:decoration-foreground">All events</Link>
      </CardHeader>
      <CardContent className="px-0 pb-2">
        {events.error && <p className="px-5 text-sm text-destructive">{"Couldn't load the events."}</p>}
        {!events.error && today.length === 0 && (
          <p className="px-5 pb-3 text-sm text-muted-foreground">
            No events today.{" "}
            {next
              ? <>Next: <Link href={`/events/view?id=${next.id}`} className="font-medium text-foreground underline underline-offset-4 decoration-foreground/30">{next.name}</Link> ({formatDate(next.startTime)}).</>
              : "None planned yet."}
          </p>
        )}
        {today.length > 0 && <div className="overflow-x-auto">
          <table className="w-full min-w-[640px] text-sm">
            <thead>
              <tr className="border-y bg-background text-left text-xs text-muted-foreground">
                <th className="px-5 py-2 font-medium">Event</th>
                <th className="px-3 py-2 font-medium">Status</th>
                <HintTh label="Booked" className="px-3 py-2 text-right font-medium" />
                <HintTh label="Arrived" className="px-3 py-2 text-right font-medium" />
                <HintTh label="Waiting" className="px-3 py-2 text-right font-medium" />
                <HintTh label="Donated" className="px-3 py-2 text-right font-medium" />
                <HintTh label="Deferred" className="px-5 py-2 text-right font-medium" />
              </tr>
            </thead>
            <tbody>
              {today.map((e) => {
                const o = outcomes.get(e.id);
                const status = derivedStatus(e);
                const waiting = o?.waiting ?? 0;
                return (
                  <tr key={e.id} className="group relative cursor-pointer border-b last:border-0 hover:bg-background">
                    <td className="px-5 py-3">
                      <Link href={`/events/view?id=${e.id}`} className={table.rowLink}>{e.name}</Link>
                      <p className="text-xs text-muted-foreground">{formatTime(e.startTime)} – {formatTime(e.endTime)} · {e.locationName}</p>
                    </td>
                    <td className="px-3 py-3">
                      <span className="inline-flex items-center gap-1.5 rounded-full border px-2 py-0.5 text-xs font-medium text-foreground/80">
                        <span className={`h-1.5 w-1.5 rounded-full ${status === "ongoing" ? "bg-ok" : status === "upcoming" ? "bg-info" : "bg-muted-foreground"}`} aria-hidden />
                        {STATUS_LABEL[status]}
                      </span>
                    </td>
                    <td className="px-3 py-3 text-right">{e.maxCapacity ? `${o?.booked ?? 0} / ${e.maxCapacity}` : o?.booked ?? 0}</td>
                    <td className="px-3 py-3 text-right">{o?.arrived ?? 0}</td>
                    <td className={`px-3 py-3 text-right ${waiting > 0 ? "font-medium text-wait" : ""}`}>{waiting}</td>
                    <td className="px-3 py-3 text-right">{o?.donated ?? 0}</td>
                    <td className="px-5 py-3 text-right">{o?.deferred ?? 0}</td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>}
        <div className="mt-2 border-t">
          <p className="px-5 pt-3 pb-1 text-sm font-medium">Next 7 days</p>
          {week.length === 0
            ? <p className="px-5 pb-3 text-sm text-muted-foreground">No events in the next 7 days.</p>
            : <ul className="divide-y">{week.map((e) => <UpcomingRow key={e.id} e={e} />)}</ul>}
        </div>
      </CardContent>
    </Card>
  );
}
