"use client";
import { Suspense, useEffect, useMemo, useRef, useState } from "react";
import Link from "next/link";
import { collection } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { useUrlFilters } from "@/lib/hooks/use-url-filters";
import { donationFromDoc, donationsToCsv } from "@/lib/data/donations";
import { eventFromDoc } from "@/lib/data/events";
import { appealFromDoc, appealNumbers, displayStatus, APPEAL_STATUS_LABELS } from "@/lib/data/appeals";
import { deferralFromDoc } from "@/lib/data/deferrals";
import { checkInFromDoc } from "@/lib/data/on-site";
import {
  appealsToCsv, deferralsToCsv, downloadCsv, eventOutcomes, eventsHeld, eventsToCsv, summarizeDonations,
  withinRange, type EventOutcome,
} from "@/lib/data/reports";
import { appealEfficiency, deferralRates, donationTrend, donorStats, type DonorFacts } from "@/lib/data/report-stats";
import { myKadBirthDate } from "@/lib/utils/donor-identity";
import { toIso } from "@/lib/data/convert";
import { DonorCard, EventTable, TrendChart } from "@/components/reports/report-sections";
import { dateKey, previousPeriod, rangeBounds, rangeIsBackwards, rangeLabel, rangeQuery } from "@/lib/dashboard/date-ranges";
import { percentTrend, type Trend } from "@/lib/dashboard/comparisons";
import { BLOOD_TYPES } from "@/lib/utils/blood-type-colors";
import { ArrowDown, ArrowUp, ChevronDown, ChevronRight, Download, Printer } from "lucide-react";
import { PageBody, PageHeader } from "@/components/ui/page-header";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { DateRangeFilter } from "@/components/ui/date-range-filter";
import { friendlyError } from "@/lib/utils/errors";
import { formatDateTime } from "@/lib/utils/format";
import { cn } from "@/lib/utils/cn";

/** A report figure: links to the records behind it and compares with the period before. */
function Stat({ label, value, unit, href, trend, lines = [] }: {
  label: string;
  value: string | number;
  unit?: string;
  href: string;
  trend?: Trend | null;
  lines?: string[];
}) {
  return (
    <Link
      href={href}
      aria-label={`${label}: ${value}${unit ? ` ${unit}` : ""}. Open the records`}
      className="group block rounded-xl focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
    >
      <Card className="h-full p-5 transition-colors group-hover:border-foreground/20 group-hover:bg-background">
        <div className="flex items-center justify-between gap-2">
          <p className="text-sm font-medium text-muted-foreground">{label}</p>
          <ChevronRight className="h-4 w-4 opacity-0 transition-opacity group-hover:opacity-100 print:hidden" aria-hidden />
        </div>
        <p className="mt-2 text-[28px] font-semibold leading-none tracking-[-0.03em]">
          {value}
          {unit && <span className="ml-1 text-sm font-normal tracking-normal text-muted-foreground">{unit}</span>}
        </p>
        {trend && (
          <p className="mt-2 flex items-center gap-1 text-xs text-muted-foreground">
            {trend.direction === "up" && <ArrowUp className="h-3.5 w-3.5 text-ok" strokeWidth={2} aria-label="Up" />}
            {trend.direction === "down" && <ArrowDown className="h-3.5 w-3.5 text-crimson" strokeWidth={2} aria-label="Down" />}
            <span className={trend.direction === "up" ? "text-ok" : trend.direction === "down" ? "text-crimson" : undefined}>{trend.text}</span>
          </p>
        )}
        {lines.map((line) => <p key={line} className="mt-1 text-xs text-muted-foreground">{line}</p>)}
      </Card>
    </Link>
  );
}

/** The page's Export menu: the CSV downloads and printing the report. */
function ExportMenu({ items }: { items: { label: string; count?: number; icon?: "print"; onClick: () => void }[] }) {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (!open) return;
    const close = (e: MouseEvent) => { if (!ref.current?.contains(e.target as Node)) setOpen(false); };
    const esc = (e: KeyboardEvent) => { if (e.key === "Escape") setOpen(false); };
    document.addEventListener("mousedown", close);
    document.addEventListener("keydown", esc);
    return () => { document.removeEventListener("mousedown", close); document.removeEventListener("keydown", esc); };
  }, [open]);
  return (
    <div ref={ref} className="relative">
      <Button variant="outline" aria-haspopup="menu" aria-expanded={open} onClick={() => setOpen((v) => !v)}>
        <Download />Export<ChevronDown className="opacity-60" />
      </Button>
      {open && (
        <div role="menu" className="absolute right-0 z-30 mt-1.5 w-64 rounded-lg border bg-popover p-1 shadow-float">
          {items.map((item) => (
            <button
              key={item.label}
              role="menuitem"
              disabled={item.count === 0}
              onClick={() => { setOpen(false); item.onClick(); }}
              className={cn(
                "flex w-full items-center justify-between gap-2 rounded-md px-2.5 py-2 text-left text-sm hover:bg-secondary disabled:pointer-events-none disabled:opacity-50",
                item.icon === "print" && "mt-1 border-t pt-2.5",
              )}
            >
              <span className="inline-flex items-center gap-2">
                {item.icon === "print" && <Printer className="h-4 w-4" aria-hidden />}
                {item.label}
              </span>
              {item.count !== undefined && <span className="text-xs text-muted-foreground">{item.count} rows</span>}
            </button>
          ))}
        </div>
      )}
    </div>
  );
}

function Row({ label, value }: { label: string; value: string | number }) {
  return (
    <div className="flex justify-between border-b last:border-0 py-2">
      <span className="text-muted-foreground">{label}</span>
      <span className="font-medium">{value}</span>
    </div>
  );
}

type Kind = "all" | "whole_blood" | "component";
const KINDS: { value: Kind; label: string }[] = [
  { value: "all", label: "All" },
  { value: "whole_blood", label: "Whole blood" },
  { value: "component", label: "Component" },
];

const DEFAULTS = { range: "month", from: "", to: "" };
const plural = (n: number, word: string) => `${n} ${word}${n === 1 ? "" : "s"}`;

export default function ReportsPage() {
  return (
    <Suspense fallback={<div className="p-8 text-muted-foreground">Loading…</div>}>
      <Reports />
    </Suspense>
  );
}

function Reports() {
  const { filters, update } = useUrlFilters(DEFAULTS);
  const range = { range: filters.range, from: filters.from, to: filters.to };
  const backwards = rangeIsBackwards(range);
  const bounds = rangeBounds(range);
  const from = bounds?.from ?? "";
  const to = bounds?.to ?? "";
  const previous = previousPeriod(range);
  const [kind, setKind] = useState<Kind>("all");

  const recordsQuery = useMemo(() => collection(firestore, "donationRecords"), []);
  const usersQuery = useMemo(() => collection(firestore, "users"), []);
  const eventsQuery = useMemo(() => collection(firestore, "events"), []);
  const requestsQuery = useMemo(() => collection(firestore, "emergencyAppeals"), []);
  const adminsQuery = useMemo(() => collection(firestore, "admins"), []);
  const rawRecords = useFirestoreQuery(recordsQuery, (d) => ({ id: d.id, data: d.data() }));
  const users = useFirestoreQuery(usersQuery, (d) => {
    const data = d.data();
    const facts: DonorFacts = {
      id: d.id,
      createdAt: toIso(data.createdAt),
      dateOfBirth: toIso(data.dateOfBirth) ?? myKadBirthDate(data.icPassport ?? ""),
      race: data.race ?? "",
    };
    return { id: d.id, fullName: (data.fullName as string) ?? "", bloodNo: (data.bloodNo as string) ?? "", facts };
  });
  const events = useFirestoreQuery(eventsQuery, (d) => eventFromDoc(d.id, d.data()));
  const requests = useFirestoreQuery(requestsQuery, (d) => appealFromDoc(d.id, d.data()));
  const admins = useFirestoreQuery(adminsQuery, (d) => [d.id, (d.data().fullName as string | undefined) || d.id] as const);
  const bookingsQuery = useMemo(() => collection(firestore, "bookings"), []);
  const checkInsQuery = useMemo(() => collection(firestore, "checkIns"), []);
  const deferralsQuery = useMemo(() => collection(firestore, "deferrals"), []);
  const bookings = useFirestoreQuery(bookingsQuery, (d) => ({
    userId: (d.data().userId as string) ?? "", eventId: (d.data().eventId as string) ?? "", status: (d.data().status as string) ?? "",
  }));
  const checkIns = useFirestoreQuery(checkInsQuery, (d) => checkInFromDoc(d.data()));
  const deferrals = useFirestoreQuery(deferralsQuery, (d) => deferralFromDoc(d.id, d.data()));

  const loading = rawRecords.loading || users.loading || events.loading || requests.loading
    || bookings.loading || checkIns.loading || deferrals.loading;
  const error = rawRecords.error ?? users.error ?? events.error ?? requests.error
    ?? bookings.error ?? checkIns.error ?? deferrals.error;

  const donors = useMemo(() => new Map(users.data.map((u) => [u.id, { fullName: u.fullName, bloodNo: u.bloodNo }])), [users.data]);
  const adminNames = useMemo(() => new Map(admins.data), [admins.data]);
  const allRecords = useMemo(
    () => rawRecords.data
      .map((r) => donationFromDoc(r.id, r.data, donors))
      .sort((a, b) => b.donationDate.localeCompare(a.donationDate)),
    [rawRecords.data, donors],
  );
  const inRange = (iso: string | null, f: string, t: string) => !!iso && withinRange(iso, f, t);
  const records = useMemo(() => allRecords.filter((r) => inRange(r.donationDate, from, to)), [allRecords, from, to]);
  const appealNos = useMemo(() => appealNumbers(requests.data), [requests.data]);
  const appealLabels = useMemo(
    () => new Map(requests.data.map((a) => [a.id, `${appealNos.get(a.id)} · ${a.bloodType} appeal · ${a.hospital}`])),
    [requests.data, appealNos],
  );
  const eventsInRange = useMemo(
    // A voided event was a mistake: it is not counted anywhere, not even as cancelled.
    () => events.data.filter((e) => !e.voided && inRange(e.startTime, from, to)).sort((a, b) => a.startTime.localeCompare(b.startTime)),
    [events.data, from, to],
  );
  const requestsInRange = useMemo(
    () => requests.data.filter((r) => inRange(r.createdAt, from, to)).sort((a, b) => b.createdAt.localeCompare(a.createdAt)),
    [requests.data, from, to],
  );
  const deferralsInRange = useMemo(
    () => deferrals.data.filter((d) => inRange(d.createdAt, from, to)),
    [deferrals.data, from, to],
  );

  const outcomes = useMemo(
    () => eventOutcomes(eventsInRange, { bookings: bookings.data, checkIns: checkIns.data, records: allRecords, deferrals: deferrals.data }),
    [eventsInRange, bookings.data, checkIns.data, allRecords, deferrals.data],
  );
  // Turnout over the events in range that are over, so no-shows are final.
  const turnout = eventsInRange
    .map((e) => outcomes.get(e.id))
    .filter((o): o is EventOutcome => o !== undefined && o.noShows !== null)
    .reduce((t, o) => ({
      events: t.events + 1, booked: t.booked + o.booked, arrived: t.arrived + o.arrived,
      deferred: t.deferred + o.deferred, noShows: t.noShows + (o.noShows ?? 0),
    }), { events: 0, booked: 0, arrived: 0, deferred: 0, noShows: 0 });
  const summary = summarizeDonations(records);
  const deferralStats = deferralRates(deferralsInRange, summary.count);
  const efficiency = appealEfficiency(requestsInRange, allRecords);
  const trendFrom = from && from !== "0000-01-01"
    ? from
    : allRecords.length ? dateKey(allRecords[allRecords.length - 1].donationDate) : dateKey(new Date());
  const chart = donationTrend(records, trendFrom, to && to !== "9999-12-31" ? to : dateKey(new Date()));
  const donorFigures = donorStats(users.data.map((u) => u.facts), allRecords, from || "0000-01-01", to || "9999-12-31");
  const held = eventsHeld(eventsInRange);
  const requestCounts = requestsInRange.reduce<Record<string, number>>((acc, r) => {
    const s = displayStatus(r);
    acc[s] = (acc[s] ?? 0) + 1;
    return acc;
  }, {});
  const unitsAppealed = requestsInRange.reduce((sum, r) => sum + r.unitsNeeded, 0);
  const unitsDonated = requestsInRange.reduce((sum, r) => sum + r.unitsCollected, 0);

  // The same figures for the period before, for the ↑ / ↓ under each.
  const before = useMemo(() => {
    if (!previous) return null;
    const recs = allRecords.filter((r) => inRange(r.donationDate, previous.from, previous.to));
    const s = summarizeDonations(recs);
    return {
      count: s.count,
      volume: s.totalVolumeMl,
      held: eventsHeld(events.data.filter((e) => !e.voided && inRange(e.startTime, previous.from, previous.to))).held,
      appeals: requests.data.filter((r) => inRange(r.createdAt, previous.from, previous.to)).length,
    };
  }, [previous?.from, previous?.to, allRecords, events.data, requests.data]); // eslint-disable-line react-hooks/exhaustive-deps
  const trend = (now: number, then: number | undefined) =>
    before && previous && then !== undefined ? percentTrend(now, then, previous.against) : null;

  // Volume by blood type, for all donations or one kind.
  const kindRecords = kind === "all" ? records : records.filter((r) => r.donationType === kind);
  const byType = summarizeDonations(kindRecords);
  const maxVolume = Math.max(1, ...Object.values(byType.byBloodType));

  const days = rangeQuery(bounds);
  const withDays = (path: string, extra: Record<string, string> = {}) => {
    const q = new URLSearchParams(days);
    for (const [k, v] of Object.entries(extra)) q.set(k, v);
    const s = q.toString();
    return s ? `${path}?${s}` : path;
  };
  const appealsLink = (tab: string) => {
    const q = new URLSearchParams({ tab });
    if (bounds && from !== "0000-01-01") q.set("cfrom", from);
    if (bounds && to !== "9999-12-31") q.set("cto", to);
    return `/emergency?${q}`;
  };
  const rangeText = bounds ? rangeLabel({ range: "custom", from: from === "0000-01-01" ? "" : from, to: to === "9999-12-31" ? "" : to }) : "All time";
  const suffix = `${from && from !== "0000-01-01" ? from : "start"}_to_${to && to !== "9999-12-31" ? to : "today"}`;
  const eventNames = useMemo(() => new Map(events.data.map((e) => [e.id, e.name])), [events.data]);

  return (
    <PageBody>
      <div className="hidden print:block">
        <p className="text-lg font-semibold">Blood donation report · {rangeText}</p>
        <p className="text-xs text-muted-foreground">Printed {formatDateTime(new Date())}</p>
      </div>
      <PageHeader
        title="Reports"
        description="Figures for a date range, in Malaysian time. Cancelled donation records are never counted."
        className="print:hidden"
        actions={
          <>
            <DateRangeFilter
              label="Report period"
              presets={["month", "lastmonth", "quarter", "year", "lastyear"]}
              value={range}
              onChange={(r) => update(r)}
              anyLabel="All time"
            />
            <ExportMenu
              items={[
                { label: "Donations CSV", count: records.length, onClick: () => downloadCsv(donationsToCsv(records, adminNames, appealLabels), `donations_${suffix}.csv`) },
                { label: "Events CSV", count: eventsInRange.length, onClick: () => downloadCsv(eventsToCsv(eventsInRange, allRecords, outcomes), `events_${suffix}.csv`) },
                { label: "Appeals CSV", count: requestsInRange.length, onClick: () => downloadCsv(appealsToCsv(requestsInRange, appealNos), `appeals_${suffix}.csv`) },
                { label: "Deferrals CSV", count: deferralsInRange.length, onClick: () => downloadCsv(deferralsToCsv(deferralsInRange, donors, eventNames, adminNames), `deferrals_${suffix}.csv`) },
                { label: "Print report / Save as PDF", icon: "print", onClick: () => window.print() },
              ]}
            />
          </>
        }
      />

      {loading && <p className="text-sm text-muted-foreground">Loading…</p>}
      {error && <p className="text-sm text-destructive">Could not load report data: {friendlyError(error)}</p>}

      {backwards ? (
        <Card className="p-6">
          <p className="font-medium">The start date is after the end date.</p>
          <p className="mt-1 text-sm text-muted-foreground">Pick a start date on or before the end date to see the report.</p>
        </Card>
      ) : (
      <>
      <div className="grid grid-cols-2 gap-4 xl:grid-cols-4">
        <Stat
          label="Donations"
          value={summary.count}
          href={withDays("/donations")}
          trend={trend(summary.count, before?.count)}
          lines={[`${summary.atEvents} at events · ${summary.forAppeals} for appeals`, `Whole blood ${summary.wholeBlood} · Component ${summary.component}`]}
        />
        <Stat
          label="Volume collected"
          value={summary.totalVolumeMl.toLocaleString("en-MY")}
          unit="ml"
          href={withDays("/donations")}
          trend={trend(summary.totalVolumeMl, before?.volume)}
        />
        <Stat
          label="Events held"
          value={held.held}
          href={withDays("/events", { tab: "all" })}
          trend={trend(held.held, before?.held)}
          lines={held.upcoming > 0 ? [`${held.upcoming} still to come in this period`] : []}
        />
        <Stat
          label="Appeals"
          value={requestsInRange.length}
          href={appealsLink("all")}
          trend={trend(requestsInRange.length, before?.appeals)}
          lines={["Created in this period"]}
        />
      </div>

      <TrendChart unit={chart.unit} buckets={chart.buckets} />

      <div className="grid grid-cols-[minmax(0,1fr)] gap-4 xl:grid-cols-2">
        <Card>
          <CardHeader className="flex flex-row flex-wrap items-center justify-between gap-2 space-y-0">
            <CardTitle className="text-base">Volume by blood type</CardTitle>
            <div role="radiogroup" aria-label="Donation type" className="inline-flex rounded-lg border bg-card p-0.5 print:hidden">
              {KINDS.map((k) => (
                <button
                  key={k.value}
                  type="button"
                  role="radio"
                  aria-checked={kind === k.value}
                  onClick={() => setKind(k.value)}
                  className={cn("h-7 rounded-md px-2.5 text-xs font-medium", kind === k.value ? "bg-secondary text-foreground" : "text-muted-foreground hover:text-foreground")}
                >
                  {k.label}
                </button>
              ))}
            </div>
          </CardHeader>
          <CardContent className="space-y-0.5 text-sm">
            {BLOOD_TYPES.map((t) => {
              const ml = byType.byBloodType[t] ?? 0;
              const n = byType.countByBloodType[t] ?? 0;
              const pct = byType.totalVolumeMl > 0 ? Math.round((ml / byType.totalVolumeMl) * 100) : 0;
              return (
                <Link
                  key={t}
                  href={withDays("/donations", { blood: t })}
                  aria-label={`${t}: ${ml} ml, ${plural(n, "donation")}, ${pct}% of the volume. Open these records`}
                  className="-mx-2 flex items-center gap-3 rounded-md px-2 py-1 hover:bg-secondary"
                >
                  <span className="w-10 font-semibold">{t}</span>
                  <div className="h-1.5 flex-1 overflow-hidden rounded-full bg-secondary">
                    <div className="h-full rounded-full bg-foreground/80" style={{ width: `${(ml / maxVolume) * 100}%` }} />
                  </div>
                  <span className="min-w-[13rem] shrink-0 whitespace-nowrap text-right tabular-nums text-muted-foreground">
                    {ml.toLocaleString("en-MY")} ml · {plural(n, "donation")} · {pct}%
                  </span>
                </Link>
              );
            })}
          </CardContent>
        </Card>

        <Card>
          <CardHeader><CardTitle className="text-base">Appeals by status</CardTitle></CardHeader>
          <CardContent className="space-y-1 text-sm">
            {(["active", "fulfilled", "expired", "closed"] as const).map((s) => (
              <Link key={s} href={appealsLink(s)} className="-mx-2 flex justify-between rounded-md border-b px-2 py-2 last-of-type:border-0 hover:bg-secondary">
                <span className="text-muted-foreground">{APPEAL_STATUS_LABELS[s]}</span>
                <span className="font-medium">{requestCounts[s] ?? 0}</span>
              </Link>
            ))}
            <p className="pt-2 text-muted-foreground">
              Of the appeals created in this period, {unitsDonated} of {unitsAppealed} units asked for have been donated so far (as of today).
            </p>
            <div className="mt-3 border-t pt-3">
              <Row
                label="Fulfilled rate (appeals that have ended)"
                value={efficiency.ended > 0 ? `${efficiency.fulfilled} of ${efficiency.ended} · ${efficiency.rate}%` : "None ended yet"}
              />
              {efficiency.averageDays.map((a) => (
                <Row
                  key={a.urgency}
                  label={`${a.label}: average time to fill`}
                  value={a.days === null ? "—" : `${a.days} day${a.days === 1 ? "" : "s"} (${a.filled} filled)`}
                />
              ))}
              <p className="pt-2 text-xs text-muted-foreground">Time to fill runs from creating the appeal to the donation that made up the last unit.</p>
            </div>
          </CardContent>
        </Card>

        <Card>
          <CardHeader><CardTitle className="text-base">Turnout at events</CardTitle></CardHeader>
          <CardContent className="space-y-1 text-sm">
            {turnout.events === 0 ? (
              <p className="text-muted-foreground">No event in this range is over yet.</p>
            ) : (
              <>
                <Row label="Booked" value={turnout.booked} />
                <Row label="Came (booked and walk-in)" value={turnout.arrived} />
                <Row label="Deferred on site" value={turnout.deferred} />
                <Row label="Booked but did not come" value={turnout.noShows} />
                <p className="pt-2 text-muted-foreground">
                  Over {plural(turnout.events, "finished event")}
                  {turnout.booked > 0 ? `; ${Math.round(((turnout.booked - turnout.noShows) / turnout.booked) * 100)}% of booked donors came.` : "."}
                </p>
              </>
            )}
          </CardContent>
        </Card>

        <Card>
          <CardHeader><CardTitle className="text-base">Deferrals by reason</CardTitle></CardHeader>
          <CardContent className="space-y-1 text-sm">
            {deferralStats.deferred === 0 && <p className="text-muted-foreground">No donor was deferred in this range.</p>}
            {deferralStats.deferred > 0 && (
              <p className="pb-2 text-muted-foreground">
                <span className="text-[22px] font-semibold tracking-[-0.02em] text-foreground">{deferralStats.rate}%</span>
                {" "}of donors seen were deferred ({deferralStats.deferred} of {deferralStats.seen}).
              </p>
            )}
            {deferralStats.reasons.map((r) => <Row key={r.reason} label={r.reason} value={`${r.count} · ${r.rate}%`} />)}
            {deferralStats.deferred > 0 && (
              <p className="pt-2 text-muted-foreground">
                Donors seen = donations plus deferrals in this period. Deferrals cancelled as mistakes are not counted. A common reason is worth covering in the donor guidance.
              </p>
            )}
          </CardContent>
        </Card>
      </div>

      <div className="grid grid-cols-[minmax(0,1fr)] gap-4 xl:grid-cols-2">
        <DonorCard stats={donorFigures} />
        <EventTable events={eventsInRange} outcomes={outcomes} />
      </div>
      </>
      )}
    </PageBody>
  );
}

