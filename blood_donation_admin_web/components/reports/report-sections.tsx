"use client";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { chartScale } from "@/lib/dashboard/donation-trend";
import { rangeQuery } from "@/lib/dashboard/date-ranges";
import { AGE_GROUPS, type DonorStats, type TrendBucket } from "@/lib/data/report-stats";
import type { EventOutcome } from "@/lib/data/reports";
import type { EventRecord } from "@/lib/data/events";
import { derivedStatus } from "@/lib/data/events";
import { sortRows, useSort } from "@/lib/hooks/use-sort";
import { formatDate } from "@/lib/utils/format";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { SortableTh, table } from "@/components/ui/page-header";

const W = 760;
const H = 170;
const LEFT = 30;
const TOP = 18;
const BASE = 150;

/** Donations per week or month over the report period; a bar opens those days' records. */
export function TrendChart({ unit, buckets }: { unit: "week" | "month"; buckets: TrendBucket[] }) {
  const router = useRouter();
  const { max, step } = chartScale(Math.max(0, ...buckets.map((b) => b.count)));
  const y = (v: number) => BASE - (v / max) * (BASE - TOP);
  const slot = buckets.length ? (W - LEFT) / buckets.length : 1;
  const barW = Math.min(36, slot * 0.6);
  const ticks = Array.from({ length: max / step + 1 }, (_, i) => i * step);
  const total = buckets.reduce((s, b) => s + b.count, 0);
  // Label every bar when there are few, otherwise every other one.
  const every = buckets.length > 14 ? 2 : 1;
  return (
    <Card>
      <CardHeader className="pb-2">
        <CardTitle className="text-base">Donation trend</CardTitle>
        <CardDescription>
          {total} donation{total === 1 ? "" : "s"} by {unit}{unit === "week" ? " (each bar starts on the day shown)" : ""}. Click a bar to see its records.
        </CardDescription>
      </CardHeader>
      <CardContent>
        {buckets.length === 0 ? (
          <p className="text-sm text-muted-foreground">Nothing to show yet: this period has not started.</p>
        ) : (
          <svg viewBox={`0 0 ${W} ${H + 22}`} className="h-auto w-full" role="img" aria-label={`Bar chart of donations by ${unit}`}>
            {ticks.map((t) => (
              <g key={t}>
                <line x1={LEFT} x2={W} y1={y(t)} y2={y(t)} stroke="rgba(17,17,19,.07)" />
                <text x={LEFT - 8} y={y(t) + 4} textAnchor="end" className="fill-muted-foreground text-[11px]">{t}</text>
              </g>
            ))}
            {buckets.map((b, i) => {
              const x = LEFT + i * slot + (slot - barW) / 2;
              const h = Math.max(b.count > 0 ? 2 : 0, BASE - y(b.count));
              return (
                <g
                  key={b.from}
                  className="group cursor-pointer"
                  role="link"
                  tabIndex={0}
                  aria-label={`${b.label}: ${b.count} donations. Open these records`}
                  onClick={() => router.push(`/donations?${rangeQuery(b)}`)}
                  onKeyDown={(e) => { if (e.key === "Enter") router.push(`/donations?${rangeQuery(b)}`); }}
                >
                  <rect x={LEFT + i * slot} y={TOP} width={slot} height={BASE - TOP} fill="transparent" />
                  <rect x={x} y={BASE - h} width={barW} height={h} rx={4} fill="#6F8FE3" className="group-hover:fill-[#2F5BD3]" />
                  {b.count > 0 && <text x={x + barW / 2} y={BASE - h - 5} textAnchor="middle" className="fill-foreground text-[11px]">{b.count}</text>}
                  {i % every === 0 && <text x={x + barW / 2} y={BASE + 16} textAnchor="middle" className="fill-muted-foreground text-[11px]">{b.label}</text>}
                </g>
              );
            })}
          </svg>
        )}
      </CardContent>
    </Card>
  );
}

function Line({ label, value, hint }: { label: string; value: number | string; hint?: string }) {
  return (
    <div className="flex items-baseline justify-between gap-3 border-b py-2 last:border-0">
      <span className="text-muted-foreground">{label}</span>
      <span className="text-right"><span className="font-medium">{value}</span>{hint && <span className="ml-1.5 text-xs text-muted-foreground">{hint}</span>}</span>
    </div>
  );
}

const pct = (n: number, of: number) => (of > 0 ? `${Math.round((n / of) * 100)}%` : "0%");

/** Who gave blood in the period: new, first-time and returning donors, by age and race. */
export function DonorCard({ stats }: { stats: DonorStats }) {
  const aged = AGE_GROUPS.reduce((s, g) => s + stats.byAge[g], 0);
  return (
    <Card>
      <CardHeader><CardTitle className="text-base">Donors</CardTitle></CardHeader>
      <CardContent className="space-y-5 text-sm">
        <div>
          <Line label="Gave blood (each person once)" value={stats.donors} />
          <Line label="First time ever" value={stats.firstTime} hint={pct(stats.firstTime, stats.donors)} />
          <Line label="Came back (gave before)" value={stats.returning} hint={pct(stats.returning, stats.donors)} />
          <Line label="New registrations" value={stats.newDonors} />
          <Line label="No donation for over 12 months (as of today)" value={stats.lapsed} />
        </div>
        <div className="grid gap-5 sm:grid-cols-2">
          <div>
            <p className="mb-1 text-xs font-medium text-muted-foreground">By age (donors in this period)</p>
            {AGE_GROUPS.map((g) => <Line key={g} label={g} value={stats.byAge[g]} hint={pct(stats.byAge[g], aged)} />)}
          </div>
          <div>
            <p className="mb-1 text-xs font-medium text-muted-foreground">By race (donors in this period)</p>
            {stats.byRace.length === 0 && <p className="py-2 text-muted-foreground">No donors in this period.</p>}
            {stats.byRace.map(([race, n]) => <Line key={race} label={race} value={n} hint={pct(n, stats.donors)} />)}
          </div>
        </div>
      </CardContent>
    </Card>
  );
}

type EventKey = "name" | "date" | "booked" | "came" | "noShow" | "donations";

/** One row per event in the period: bookings, turnout and donations; a row opens the event. */
export function EventTable({ events, outcomes }: { events: EventRecord[]; outcomes: Map<string, EventOutcome> }) {
  const { sort, toggle } = useSort<EventKey>();
  const shown = events.filter((e) => derivedStatus(e) !== "cancelled");
  const noShowRate = (o: EventOutcome | undefined) => (o && o.noShows !== null && o.booked > 0 ? o.noShows / o.booked : null);
  const rows = sortRows(shown, sort, {
    name: (e) => e.name,
    date: (e) => e.startTime,
    booked: (e) => outcomes.get(e.id)?.booked,
    came: (e) => outcomes.get(e.id)?.arrived,
    noShow: (e) => noShowRate(outcomes.get(e.id)),
    donations: (e) => outcomes.get(e.id)?.donated,
  });
  return (
    <Card>
      <CardHeader className="pb-3">
        <CardTitle className="text-base">Each event</CardTitle>
        <CardDescription>Events in this period that were not cancelled. No-shows count once an event is over.</CardDescription>
      </CardHeader>
      <CardContent className="p-0">
        <div className="overflow-x-auto">
          <table className={table.table}>
            <thead>
              <tr className={table.headRow}>
                <SortableTh label="Event" sortKey="name" sort={sort} onSort={toggle} />
                <SortableTh label="Date" sortKey="date" sort={sort} onSort={toggle} />
                <SortableTh label="Booked" sortKey="booked" sort={sort} onSort={toggle} className="text-right" />
                <SortableTh label="Came" sortKey="came" sort={sort} onSort={toggle} className="text-right" />
                <SortableTh label="Did not come" sortKey="noShow" sort={sort} onSort={toggle} className="text-right" />
                <SortableTh label="Donations" sortKey="donations" sort={sort} onSort={toggle} className="text-right" />
              </tr>
            </thead>
            <tbody>
              {rows.length === 0 && <tr><td colSpan={6} className={table.empty}>No events in this period.</td></tr>}
              {rows.map((e) => {
                const o = outcomes.get(e.id);
                const rate = noShowRate(o);
                return (
                  <tr key={e.id} className={table.linkRow}>
                    <td className={table.td}><Link href={`/events/view?id=${e.id}`} className={table.rowLink}>{e.name}</Link></td>
                    <td className={`${table.td} whitespace-nowrap text-muted-foreground`}>{formatDate(e.startTime)}</td>
                    <td className={`${table.td} text-right tabular-nums`}>{o?.booked ?? 0}</td>
                    <td className={`${table.td} text-right tabular-nums`}>{o?.arrived ?? 0}</td>
                    <td className={`${table.td} text-right tabular-nums`}>
                      {rate === null ? <span className="text-muted-foreground">{o?.noShows === null ? "Not over" : "—"}</span> : `${o!.noShows} · ${Math.round(rate * 100)}%`}
                    </td>
                    <td className={`${table.td} text-right tabular-nums`}>{o?.donated ?? 0}</td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </CardContent>
    </Card>
  );
}
