"use client";
import { useMemo } from "react";
import { useRouter } from "next/navigation";
import { collection, query, where, Timestamp } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { countsTowardTotals } from "@/lib/dashboard/donation-records";
import { TREND_DAYS, chartScale, dailyCounts, trendStart, trendSummary } from "@/lib/dashboard/donation-trend";
import { dateKey } from "@/lib/dashboard/date-ranges";
import { formatDayOfMonth, formatMonthShort } from "@/lib/utils/format";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";

// Chart geometry in viewBox units; bars are drawn to one linear scale.
const W = 760;
const H = 190;
const LEFT = 30;
const TOP = 22;
const BASE = 168;

/**
 * Donations per day for the last 14 days: one blue, with today in the darker
 * step and labelled. Crimson stays for shortages and appeals (DESIGN.md).
 * Each day opens that day's donation records.
 */
export function DonationTrend() {
  const router = useRouter();
  const from = useMemo(() => trendStart(), []);
  const recordsQuery = useMemo(
    () => query(collection(firestore, "donationRecords"), where("donationDate", ">=", Timestamp.fromDate(from))),
    [from],
  );
  const { data, loading, error } = useFirestoreQuery(recordsQuery, (d) => {
    const date = d.data().donationDate as Timestamp | undefined;
    return countsTowardTotals(d.data()) && date ? date.toDate() : null;
  });

  const days = useMemo(() => dailyCounts(data.filter((d): d is Date => d !== null)), [data]);
  const { max, step } = chartScale(Math.max(0, ...days.map((d) => d.count)));
  const y = (v: number) => BASE - (v / max) * (BASE - TOP);
  const slot = (W - LEFT) / TREND_DAYS;
  const barW = Math.min(24, slot * 0.66);
  const ticks = Array.from({ length: max / step + 1 }, (_, i) => i * step);
  const label = (d: Date) => `${formatDayOfMonth(d)} ${formatMonthShort(d)}`;
  const today = days[days.length - 1];
  const summary = trendSummary(days);
  const openDay = (day: Date) => router.push(`/donations?range=custom&from=${dateKey(day)}&to=${dateKey(day)}`);

  return (
    <Card>
      <CardHeader className="pb-2">
        <CardTitle className="text-base">Donations</CardTitle>
        <CardDescription>
          {loading || error
            ? `Per day, last ${TREND_DAYS} days`
            : `Last ${TREND_DAYS} days: ${summary.total} donation${summary.total === 1 ? "" : "s"}, about ${summary.perDay} a day. Click a day to see its records.`}
        </CardDescription>
      </CardHeader>
      <CardContent>
      {error && <p className="text-sm text-destructive">Couldn&apos;t load the trend.</p>}
      {!error && loading && <p className="text-sm text-muted-foreground">Loading…</p>}
      {!error && !loading && (
        <svg
          viewBox={`0 0 ${W} ${H + 24}`}
          className="w-full h-auto"
          role="img"
          aria-label={`Bar chart of donations per day over the last ${TREND_DAYS} days. Today: ${today.count}.`}
        >
          {ticks.map((t) => (
            <g key={t}>
              <line x1={LEFT} x2={W} y1={y(t)} y2={y(t)} stroke="rgba(17,17,19,.07)" />
              <text x={LEFT - 8} y={y(t) + 4} textAnchor="end" className="fill-muted-foreground text-[11px]">{t}</text>
            </g>
          ))}
          {days.map((d, i) => {
            const isToday = i === days.length - 1;
            const x = LEFT + i * slot + (slot - barW) / 2;
            const h = Math.max(d.count > 0 ? 2 : 0, BASE - y(d.count));
            return (
              <g key={i} className="group cursor-pointer">
                <rect
                  x={LEFT + i * slot + 2}
                  y={TOP - 10}
                  width={slot - 4}
                  height={BASE - TOP + 10}
                  rx={6}
                  role="link"
                  tabIndex={0}
                  aria-label={`${label(d.day)}: ${d.count} donation${d.count === 1 ? "" : "s"}. Open the records`}
                  onClick={() => openDay(d.day)}
                  onKeyDown={(e) => { if (e.key === "Enter" || e.key === " ") { e.preventDefault(); openDay(d.day); } }}
                  className="fill-transparent outline-none group-hover:fill-[rgba(17,17,19,0.04)] focus-visible:fill-[rgba(17,17,19,0.06)] focus-visible:stroke-[#2F5BD3]"
                >
                  <title>{`${label(d.day)}: ${d.count}`}</title>
                </rect>
                <rect x={x} y={BASE - h} width={barW} height={h} rx={4} fill={isToday ? "#2F5BD3" : "#6F8FE3"} className="pointer-events-none group-hover:fill-[#2F5BD3]" />
                {isToday && (
                  <text x={x + barW / 2} y={BASE - h - 8} textAnchor="middle" className="fill-foreground text-[11px] font-medium">{d.count}</text>
                )}
              </g>
            );
          })}
          {[0, Math.floor(TREND_DAYS / 2), TREND_DAYS - 1].map((i) => (
            <text key={i} x={LEFT + i * slot + slot / 2} y={BASE + 22} textAnchor="middle" className="fill-muted-foreground text-[11px]">
              {i === TREND_DAYS - 1 ? "Today" : label(days[i].day)}
            </text>
          ))}
        </svg>
      )}
      </CardContent>
    </Card>
  );
}
