"use client";
import { Suspense, useMemo } from "react";
import Link from "next/link";
import { collection } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { derivedStatus, eventFromDoc, eventNumbers, lowBookings } from "@/lib/data/events";
import { MALAYSIAN_STATES, inferState } from "@/lib/utils/malaysian-states";
import { AlertTriangle, Plus, UserRound } from "lucide-react";
import { DateRangeFilter } from "@/components/ui/date-range-filter";
import { ListToolbar } from "@/components/ui/list-toolbar";
import { MultiSelect } from "@/components/ui/multi-select";
import { cn } from "@/lib/utils/cn";
import { PageBody, PageHeader, SegmentedTabs, SortableTh, StatusBadge, table } from "@/components/ui/page-header";
import { sortRows, useSort } from "@/lib/hooks/use-sort";
import { useUrlFilters } from "@/lib/hooks/use-url-filters";
import { overlapsRange, rangeBounds, rangePreset } from "@/lib/dashboard/date-ranges";
import { Button } from "@/components/ui/button";
import { formatWeekdayDate, formatTime } from "@/lib/utils/format";
import { friendlyError } from "@/lib/utils/errors";
import { useRequireAdmin } from "@/lib/auth/session";

type EventState = "upcoming" | "ongoing" | "completed" | "cancelled" | "voided";
type Tab = EventState | "all";
const STATES: { value: EventState; label: string }[] = [
  { value: "upcoming", label: "Upcoming" },
  { value: "ongoing", label: "Ongoing" },
  { value: "completed", label: "Completed" },
  { value: "cancelled", label: "Cancelled" },
];
// Voided events (made by mistake) are only in their own tab, after All.
const TABS: { value: Tab; label: string }[] = [...STATES, { value: "all", label: "All" }, { value: "voided", label: "Voided" }];
/** Filters kept in the address bar (?tab=all&range=today…); the dashboard links here with them. */
const DEFAULTS = { tab: "upcoming", q: "", state: [] as string[], range: "", from: "", to: "", low: "", mine: "" };
const STATE_OPTIONS = MALAYSIAN_STATES.map((s) => ({ value: s, label: s }));

type SortKey = "name" | "date" | "time" | "location" | "status" | "booked";
const STATUS_RANK: Record<EventState, number> = { upcoming: 1, ongoing: 2, completed: 3, cancelled: 4, voided: 5 };
/** Minutes after midnight, so the Time column sorts by time of day whatever the date. */
const minuteOfDay = (iso: string) => { const d = new Date(iso); return d.getHours() * 60 + d.getMinutes(); };

export default function EventListPage() {
  return (
    <Suspense fallback={<div className="p-8 text-muted-foreground">Loading…</div>}>
      <EventList />
    </Suspense>
  );
}

function EventList() {
  const { filters, update, reset } = useUrlFilters(DEFAULTS);
  const tab: Tab = TABS.some((t) => t.value === filters.tab) ? (filters.tab as Tab) : "upcoming";
  const setTab = (t: Tab) => update({ tab: t });
  const keyword = filters.q;
  const states = filters.state;
  const low = filters.low === "1";
  const range = { range: filters.range, from: filters.from, to: filters.to };
  const bounds = useMemo(
    () => rangeBounds({ range: filters.range, from: filters.from, to: filters.to }),
    [filters.range, filters.from, filters.to],
  );
  const { sort, toggle } = useSort<SortKey>();

  const me = useRequireAdmin();
  const mine = filters.mine === "1";
  const hasActiveFilter = keyword.trim() !== "" || states.length > 0 || rangePreset(range) !== "" || low || mine;

  const eventsQuery = useMemo(() => collection(firestore, "events"), []);
  const { data: allEvents, loading, error } = useFirestoreQuery(eventsQuery, (d) => eventFromDoc(d.id, d.data()));
  const numbers = useMemo(() => eventNumbers(allEvents), [allEvents]);

  // The filters other than the tab, so each tab count says how many match.
  const matches = useMemo(() => (e: (typeof allEvents)[number]) => {
      if (!overlapsRange(e.startTime, e.endTime, bounds)) return false;
      if (low && !lowBookings(e)) return false;
      if (mine && e.ownerId !== me.id) return false;
      if (keyword.trim()) {
        const q = keyword.trim().toLowerCase();
        const hit = [e.name, e.organizer, e.locationName, numbers.get(e.id) ?? ""].some((t) => t.toLowerCase().includes(q));
        if (!hit) return false;
      }
      if (states.length > 0 && !states.includes(e.state || (inferState(`${e.address} ${e.locationName}`) ?? ""))) return false;
      return true;
  }, [bounds, low, keyword, states, numbers, mine, me.id]);
  const lowCount = useMemo(() => allEvents.filter((e) => lowBookings(e)).length, [allEvents]);

  const events = useMemo(() => {
    const shown = allEvents.filter((e) => (tab === "all" ? !e.voided : derivedStatus(e) === tab) && matches(e));
    // Soonest first while an event is still to come; most recent first once it is over (and in All).
    const ahead = tab === "upcoming" || tab === "ongoing";
    shown.sort((a, b) => (ahead ? 1 : -1) * a.startTime.localeCompare(b.startTime));
    return sortRows(shown, sort, {
      name: (e) => e.name,
      date: (e) => e.startTime,
      time: (e) => minuteOfDay(e.startTime),
      location: (e) => e.locationName,
      status: (e) => STATUS_RANK[derivedStatus(e)],
      booked: (e) => e.currentBookings,
    });
  }, [allEvents, tab, matches, sort]);

  const counts = useMemo(() => {
    const shown = allEvents.filter(matches);
    const c: Record<Tab, number> = { upcoming: 0, ongoing: 0, completed: 0, cancelled: 0, voided: 0, all: shown.filter((e) => !e.voided).length };
    for (const e of shown) c[derivedStatus(e)]++;
    return c;
  }, [allEvents, matches]);
  const columns = tab === "all" ? 6 : 5;

  return (
    <PageBody>
      <PageHeader
        title="Events"
        description="Blood donation drives: plan them, then follow bookings and turnout."
        actions={<Button asChild><Link href="/events/create"><Plus />New event</Link></Button>}
      />

      <ListToolbar
        tabs={<SegmentedTabs label="Event status" value={tab} onChange={setTab} options={TABS.map((t) => ({ ...t, count: counts[t.value] }))} />}
        extra={<>
          <Button
            variant="outline"
            aria-pressed={mine}
            title="Only the ones you look after"
            className={cn(mine && "border-foreground bg-secondary")}
            onClick={() => update({ mine: mine ? "" : "1" })}
          >
            <UserRound />Mine
          </Button>
          <Button
            variant="outline"
            aria-pressed={low}
            title="Events starting within 3 days with under 30% of places booked"
            className={cn(low && "border-[#EBCB9F] bg-[#FFF7EC] text-wait hover:bg-[#FFF7EC]")}
            onClick={() => update(low ? { low: "" } : { low: "1", tab: "upcoming" })}
          >
            <AlertTriangle />Low bookings<span className="ml-1 rounded-full bg-secondary px-1.5 text-xs tabular-nums">{lowCount}</span>
          </Button>
        </>}
        count={events.length === 1 ? "1 event" : `${events.length} events`}
        search={{ label: "Search events", placeholder: "Search name, number, organizer or place", value: keyword, onChange: (q) => update({ q }) }}
        filters={<>
          <MultiSelect label="State" allLabel="All states" noun="states" options={STATE_OPTIONS} value={states} onChange={(state) => update({ state })} />
          <DateRangeFilter label="Event date" presets={["today", "week", "next7", "month", "lastmonth"]} value={range}
            onChange={(r) => update(r)} />
        </>}
        canClear={hasActiveFilter}
        onClear={() => reset({ tab })}
      />

      {error && <p className="text-sm text-destructive">Could not load events: {friendlyError(error)}</p>}
      <div className={table.wrap}>
        <table className={table.table}>
          <thead>
            <tr className={table.headRow}>
              <SortableTh label="Event" sortKey="name" sort={sort} onSort={toggle} />
              <SortableTh label="Date" sortKey="date" sort={sort} onSort={toggle} />
              <SortableTh label="Time" sortKey="time" sort={sort} onSort={toggle} />
              <SortableTh label="Location" sortKey="location" sort={sort} onSort={toggle} />
              {tab === "all" && <SortableTh label="Status" sortKey="status" sort={sort} onSort={toggle} />}
              <SortableTh label="Booked" sortKey="booked" sort={sort} onSort={toggle} className="text-right" />
            </tr>
          </thead>
          <tbody>
            {loading && <tr><td colSpan={columns} className={table.empty}>Loading…</td></tr>}
            {!loading && !error && events.length === 0 && (
              <tr><td colSpan={columns} className={table.empty}>{low ? "No event needs more bookings: none starts within 3 days with under 30% booked." : hasActiveFilter ? "No events match these filters." : "No events here yet."}</td></tr>
            )}
            {events.map((event) => {
              const status = derivedStatus(event);
              return (
                <tr key={event.id} className={table.linkRow}>
                  <td className={table.td}>
                    <Link href={`/events/view?id=${event.id}`} className={table.rowLink}>{event.name}</Link>
                    <p className="text-xs text-muted-foreground"><span className="tabular-nums">{numbers.get(event.id)}</span> · {event.organizer}</p>
                  </td>
                  <td className={`${table.td} whitespace-nowrap`}>{formatWeekdayDate(event.startTime)}</td>
                  <td className={`${table.td} whitespace-nowrap text-muted-foreground`}>{formatTime(event.startTime)} – {formatTime(event.endTime)}</td>
                  <td className={`${table.td} max-w-[280px] truncate text-muted-foreground`}>{event.locationName}</td>
                  {tab === "all" && <td className={table.td}>
                    <StatusBadge tone={status === "ongoing" ? "ok" : status === "upcoming" ? "info" : "muted"}>{STATES.find((t) => t.value === status)?.label}</StatusBadge>
                  </td>}
                  <td className={cn(table.td, "text-right whitespace-nowrap", lowBookings(event) && "font-medium text-wait")}>{event.currentBookings}{event.maxCapacity ? ` / ${event.maxCapacity}` : ""}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </PageBody>
  );
}
