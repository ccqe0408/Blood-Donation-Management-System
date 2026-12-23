"use client";
import { useMemo } from "react";
import Link from "next/link";
import { collection, query, where, Timestamp } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { countsTowardTotals } from "@/lib/dashboard/donation-records";
import { startOfToday, startOfThisMonth, eventDayCounts, type EventSpan } from "@/lib/dashboard/date-ranges";
import { appealFromDoc, countActive } from "@/lib/data/appeals";
import { ArrowDown, ArrowUp, CalendarDays, Droplet, FlaskConical, Siren, type LucideIcon } from "lucide-react";
import { countTrend, percentTrend, samePeriodLastMonth, type Trend } from "@/lib/dashboard/comparisons";
import { Card } from "@/components/ui/card";
import { ChevronRight } from "lucide-react";

/** Volume as the overview shows it: litres from 1,000 ml up, else ml. */
export function formatVolume(ml: number): { value: string; unit: string } {
  if (ml >= 1000) return { value: (ml / 1000).toFixed(1).replace(/\.0$/, ""), unit: "L" };
  return { value: `${ml}`, unit: "ml" };
}

/** A dashboard figure; the whole card opens the list it was counted from, already filtered. */
function Figure({ title, value, unit, note, noteTone, trend, error, loading, icon: Icon, href }: {
  title: string;
  href: string;
  value: string;
  unit?: string;
  note?: string;
  noteTone?: "crimson";
  /** A comparison shown in place of the note: up in green, down in red. */
  trend?: Trend;
  error: boolean;
  loading?: boolean;
  icon: LucideIcon;
}) {
  return (
    <Link
      href={href}
      aria-label={`${title}: ${loading ? "loading" : `${value}${unit ? ` ${unit}` : ""}`}. Open the list`}
      className="group block rounded-xl focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
    >
    <Card className="h-full p-5 transition-colors group-hover:border-foreground/20 group-hover:bg-background">
      <div className="flex items-center justify-between gap-2">
        <p className="text-sm font-medium text-muted-foreground">{title}</p>
        <Icon className="h-4 w-4 text-muted-foreground group-hover:hidden" strokeWidth={1.75} aria-hidden />
        <ChevronRight className="hidden h-4 w-4 text-foreground group-hover:block" aria-hidden />
      </div>
      {error ? (
        <p className="mt-3 text-sm text-destructive">{`Couldn't load ${title.toLowerCase()}.`}</p>
      ) : (
        <>
          <p className="mt-2 text-[28px] font-semibold leading-none tracking-[-0.03em]">
            {loading ? "–" : value}
            {unit && !loading && <span className="ml-1 text-sm font-normal tracking-normal text-muted-foreground">{unit}</span>}
          </p>
          {trend && !loading ? (
            <p className="mt-2 flex items-center gap-1 text-xs text-muted-foreground">
              {trend.direction === "up" && <ArrowUp className="h-3.5 w-3.5 text-ok" strokeWidth={2} aria-label="Up" />}
              {trend.direction === "down" && <ArrowDown className="h-3.5 w-3.5 text-crimson" strokeWidth={2} aria-label="Down" />}
              <span className={trend.direction === "up" ? "text-ok" : trend.direction === "down" ? "text-crimson" : undefined}>{trend.text}</span>
            </p>
          ) : (
            <p className={noteTone === "crimson" ? "mt-2 text-xs font-medium text-crimson" : "mt-2 text-xs text-muted-foreground"}>
              {loading ? "\u00a0" : note ?? "\u00a0"}
            </p>
          )}
        </>
      )}
    </Card>
    </Link>
  );
}

export interface DonationPoint { at: Date; ml: number }

/** Today and yesterday by count, this month and the same stretch of last month by volume. */
export function donationFigures(points: (DonationPoint | null)[], todayStart: Date, monthStart: Date, lastMonthEnd: Date) {
  const yesterdayStart = new Date(todayStart.getFullYear(), todayStart.getMonth(), todayStart.getDate() - 1);
  const f = { today: 0, yesterday: 0, monthMl: 0, lastMonthMl: 0 };
  for (const p of points) {
    if (!p) continue;
    if (p.at >= todayStart) f.today++;
    else if (p.at >= yesterdayStart) f.yesterday++;
    if (p.at >= monthStart) f.monthMl += p.ml;
    else if (p.at <= lastMonthEnd) f.lastMonthMl += p.ml;
  }
  return f;
}

export function KpiRow() {
  const todayStart = useMemo(() => startOfToday(), []);
  const monthStart = useMemo(() => startOfThisMonth(), []);

  const lastMonth = useMemo(() => samePeriodLastMonth(), []);

  // Donations since the 1st of last month: enough for today, yesterday, this
  // month and the same stretch of last month.
  const donationsQuery = useMemo(
    () =>
      query(
        collection(firestore, "donationRecords"),
        where("donationDate", ">=", Timestamp.fromDate(lastMonth.start)),
      ),
    [lastMonth],
  );
  // Events that have not ended before today, split by day below: the stored
  // status never moves on as time passes.
  const eventsQuery = useMemo(
    () => query(collection(firestore, "events"), where("endTime", ">=", Timestamp.fromDate(todayStart))),
    [todayStart],
  );
  const openAppealsQuery = useMemo(
    () => query(collection(firestore, "emergencyAppeals"), where("status", "==", "active")),
    [],
  );

  const donations = useFirestoreQuery(donationsQuery, (d): DonationPoint | null =>
    countsTowardTotals(d.data())
      ? { at: (d.data().donationDate as Timestamp).toDate(), ml: (d.data().volumeMl as number | undefined) ?? 0 }
      : null,
  );
  const events = useFirestoreQuery(eventsQuery, (d): EventSpan => ({
    start: (d.data().startTime as Timestamp).toDate(),
    end: (d.data().endTime as Timestamp).toDate(),
    cancelled: d.data().status === "cancelled",
  }));
  const openAppeals = useFirestoreQuery(openAppealsQuery, (d) => appealFromDoc(d.id, d.data()));

  const figures = donationFigures(donations.data, todayStart, monthStart, lastMonth.end);
  const eventCounts = eventDayCounts(events.data);
  const appealCount = countActive(openAppeals.data);

  const volume = formatVolume(figures.monthMl);

  return (
    <div className="grid grid-cols-2 gap-4 xl:grid-cols-4">
      <Figure title="Donations today" href="/donations?range=today" value={`${figures.today}`} trend={countTrend(figures.today, figures.yesterday, "yesterday")} icon={Droplet} error={!!donations.error} loading={donations.loading} />
      <Figure
        title="Collected this month"
        href="/donations?range=month"
        value={volume.value}
        unit={volume.unit}
        trend={percentTrend(figures.monthMl, figures.lastMonthMl, "this time last month")}
        icon={FlaskConical}
        error={!!donations.error}
        loading={donations.loading}
      />
      <Figure
        title="Events today"
        href="/events?tab=all&range=today"
        value={`${eventCounts.today}`}
        note={`${eventCounts.upcoming} upcoming`}
        icon={CalendarDays}
        error={!!events.error}
        loading={events.loading}
      />
      <Figure
        title="Active appeals"
        href="/emergency?tab=active"
        value={`${appealCount}`}
        note={appealCount > 0 ? "Donors are being asked to come" : "No blood type is under appeal"}
        noteTone={appealCount > 0 ? "crimson" : undefined}
        icon={Siren}
        error={!!openAppeals.error}
        loading={openAppeals.loading}
      />
    </div>
  );
}
