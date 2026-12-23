"use client";
import { useMemo } from "react";
import {
  collection,
  query,
  where,
  Timestamp,
  type DocumentData,
  type QueryDocumentSnapshot,
} from "firebase/firestore";
import Link from "next/link";
import { TriangleAlert, Droplet, Flag, Siren } from "lucide-react";
import { firestore } from "@/lib/firebase/client";
import { appealFromDoc, displayStatus } from "@/lib/data/appeals";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { useOpenReports } from "@/lib/hooks/use-open-reports";
import { isOverdue } from "@/lib/data/donation-reports";
import { useRequireAdmin } from "@/lib/auth/session";
import { formatDate } from "@/lib/utils/format";
import { countsTowardTotals } from "@/lib/dashboard/donation-records";
import { BLOOD_TYPES } from "@/lib/utils/blood-type-colors";
import {
  COLLECTION_TARGET_ML, COLLECTION_WINDOW_DAYS, collectionLevel, collectionWindowStart, levelForPercent, type CollectionLevel,
} from "@/lib/dashboard/blood-collection";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { cn } from "@/lib/utils/cn";

/** How many alerts the card lists, most severe first. */
const SHOWN = 4;
const LEVEL_RANK: Record<CollectionLevel, number> = { Low: 0, Medium: 1, Sufficient: 2 };

/**
 * Colour by level, with the level written out too so it never rests on colour
 * alone: Low (40% or less) crimson, Medium (up to 70%) amber.
 */
const LEVEL_STYLE: Record<CollectionLevel, { box: string; tag: string }> = {
  Low: { box: "border-crimson/20 bg-crimson-soft text-crimson hover:border-crimson/40", tag: "border-crimson/30 bg-card text-crimson" },
  Medium: { box: "border-[#EBCB9F] bg-[#FFF7EC] text-wait hover:border-[#D9A866]", tag: "border-[#E3BC85] bg-card text-wait" },
  Sufficient: { box: "bg-background text-foreground hover:bg-secondary/60", tag: "bg-card text-muted-foreground" },
};

interface Alert {
  message: string;
  level: CollectionLevel;
  /** Written instead of the level, e.g. "Overdue". */
  tag?: string;
  type: "inventory" | "emergency" | "report";
  /** Where the alert leads: the appeal, or a new appeal for the short blood type. */
  href: string;
  action: string;
}

function mapRecord(doc: QueryDocumentSnapshot<DocumentData>) {
  const data = doc.data();
  return {
    bloodType: data.bloodType as string | undefined,
    volumeMl: data.volumeMl as number | undefined,
    counts: countsTowardTotals(data),
  };
}

function mapAppeal(doc: QueryDocumentSnapshot<DocumentData>) {
  return appealFromDoc(doc.id, doc.data());
}

/**
 * Raising an appeal from one low type brings in every type that is short, this
 * one first. Stock at the Low level anywhere suggests Critical, otherwise Urgent.
 */
export function raiseAppealHref(type: string, short: { type: string; level: string }[]): string {
  const types = [type, ...short.map((s) => s.type).filter((t) => t !== type)];
  const stock = short.some((s) => s.level === "Low") ? "low" : "medium";
  return `/emergency/create?bloodType=${types.map(encodeURIComponent).join(",")}&type=low_inventory&stock=${stock}`;
}

export function AlertsSection() {
  const me = useRequireAdmin();
  const openReports = useOpenReports();
  const from = useMemo(() => collectionWindowStart(), []);

  const recordsQuery = useMemo(
    () =>
      query(
        collection(firestore, "donationRecords"),
        where("donationDate", ">=", Timestamp.fromDate(from)),
      ),
    [from],
  );
  const emergencyQuery = useMemo(
    () => query(collection(firestore, "emergencyAppeals"), where("status", "==", "active")),
    [],
  );

  const {
    data: records,
    loading: recordsLoading,
    error: recordsError,
  } = useFirestoreQuery(recordsQuery, mapRecord);
  const {
    data: emergencies,
    loading: emergenciesLoading,
    error: emergenciesError,
  } = useFirestoreQuery(emergencyQuery, mapAppeal);

  const loading = recordsLoading || emergenciesLoading;
  const error = recordsError || emergenciesError;

  const alerts = useMemo<Alert[]>(() => {
    const totals = Object.fromEntries(BLOOD_TYPES.map((t) => [t, 0])) as Record<string, number>;
    for (const r of records) {
      if (!r.counts) continue;
      if (r.bloodType && r.bloodType in totals && typeof r.volumeMl === "number") {
        totals[r.bloodType] += r.volumeMl;
      }
    }

    const now = new Date();
    const open = emergencies.filter((e) => displayStatus(e, now) === "active");
    const appealed = new Set(open.map((e) => e.bloodType));

    // A blood type already under appeal needs no second prompt.
    const short = BLOOD_TYPES
      .filter((type) => !appealed.has(type))
      .map((type) => ({ type, level: collectionLevel(type, totals[type]) }))
      .filter((s) => s.level !== "Sufficient");
    const inventoryAlerts: Alert[] = short.map(({ type, level }) => ({
      type: "inventory",
      level,
      message: `${type} collection: ${totals[type]} of ${COLLECTION_TARGET_ML[type]} ml in the last ${COLLECTION_WINDOW_DAYS} days.`,
      href: raiseAppealHref(type, short),
      action: "Raise appeal",
    }));

    const emergencyAlerts: Alert[] = open.map((e) => ({
      type: "emergency",
      level: levelForPercent(e.unitsNeeded > 0 ? (e.unitsCollected / e.unitsNeeded) * 100 : 0),
      message: `${e.bloodType} appeal at ${e.hospital}: ${e.unitsCollected} of ${e.unitsNeeded} units donated.`,
      href: `/emergency/view?id=${e.id}`,
      action: "View",
    }));

    // Donor reports past their reply date, for whoever should answer and for
    // super admins. One line however many, so shortages still show.
    const late = openReports.data
      .filter((o) => isOverdue(o.report, now) && (me.role === "super_admin" || o.ownerId === me.id))
      .sort((a, b) => (a.report.dueAt ?? "").localeCompare(b.report.dueAt ?? ""));
    const first = late[0];
    const reportAlerts: Alert[] = !first ? [] : [{
      type: "report",
      level: "Low",
      tag: "Overdue",
      message: late.length === 1
        ? `Report from ${first.record?.donorName ?? "a donor"} about a donation record: the reply was due ${formatDate(first.report.dueAt!)}.`
        : `${late.length} donor reports are past their reply date, the oldest since ${formatDate(first.report.dueAt!)}.`,
      href: late.length === 1 ? `/donations?report=open&record=${first.report.id}` : "/donations?report=open",
      action: late.length === 1 ? "Reply" : "View",
    }];

    // Overdue reports, then most severe first; at the same level, appeals before collection.
    return [...reportAlerts, ...emergencyAlerts, ...inventoryAlerts].sort((a, b) => LEVEL_RANK[a.level] - LEVEL_RANK[b.level]);
  }, [records, emergencies, openReports.data, me.id, me.role]);

  const shown = alerts.slice(0, SHOWN);
  const more = alerts.length - shown.length;

  return (
    <Card>
      <CardHeader>
        <CardTitle className="text-base flex items-center gap-2">
          <TriangleAlert className="h-[18px] w-[18px] shrink-0 text-wait" strokeWidth={1.6} />
          Alerts
        </CardTitle>
      </CardHeader>
      <CardContent className="space-y-2">
        {error && <p className="text-sm text-destructive">Couldn&apos;t load alerts.</p>}
        {openReports.error && <p className="text-sm text-destructive">Couldn&apos;t check for overdue donor reports.</p>}
        {!error && loading && <p className="text-sm text-muted-foreground">Loading…</p>}
        {!error && !loading && shown.length === 0 && (
          <p className="text-sm text-muted-foreground">No alerts at this time.</p>
        )}
        {!error &&
          !loading &&
          shown.map((a, i) => (
            <p
              key={i}
              className={cn(
                "group relative cursor-pointer text-sm flex items-center gap-2.5 rounded-lg border px-3 py-2.5 transition-colors",
                LEVEL_STYLE[a.level].box,
              )}
            >
              {a.type === "report" ? (
                <Flag className="h-4 w-4 shrink-0" strokeWidth={1.6} aria-hidden />
              ) : a.type === "emergency" ? (
                <Siren className="h-4 w-4 shrink-0" strokeWidth={1.6} aria-hidden />
              ) : (
                <Droplet className="h-4 w-4 shrink-0" strokeWidth={1.6} aria-hidden />
              )}
              <span className={cn("shrink-0 rounded border px-1.5 text-[11px] font-semibold leading-[18px]", LEVEL_STYLE[a.level].tag)}>{a.tag ?? a.level}</span>
              <span className="flex-1">{a.message}</span>
              <Link href={a.href} className="shrink-0 text-xs font-medium underline underline-offset-4 decoration-current/40 group-hover:decoration-current focus-visible:outline-none after:absolute after:inset-0 after:rounded-lg after:content-[''] focus-visible:after:ring-2 focus-visible:after:ring-ring">{a.action}</Link>
            </p>
          ))}
        {!error && !loading && more > 0 && (
          <p className="px-1 pt-1 text-xs text-muted-foreground">And {more} more {more === 1 ? "alert" : "alerts"}.</p>
        )}
      </CardContent>
    </Card>
  );
}
