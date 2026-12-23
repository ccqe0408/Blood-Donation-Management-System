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
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { countsTowardTotals } from "@/lib/dashboard/donation-records";
import { BLOOD_TYPES } from "@/lib/utils/blood-type-colors";
import {
  COLLECTION_TARGET_ML,
  COLLECTION_WINDOW_DAYS,
  collectionLevel,
  collectionLevelColor,
  collectionPercent,
  collectionWindowStart,
} from "@/lib/dashboard/blood-collection";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";

function mapRecord(doc: QueryDocumentSnapshot<DocumentData>) {
  const data = doc.data();
  return {
    bloodType: data.bloodType as string | undefined,
    volumeMl: data.volumeMl as number | undefined,
    counts: countsTowardTotals(data),
  };
}

/** Blood collected per type over the last 35 days against each type's target. */
export function BloodInventorySection() {
  const from = useMemo(() => collectionWindowStart(), []);

  const recordsQuery = useMemo(
    () => query(collection(firestore, "donationRecords"), where("donationDate", ">=", Timestamp.fromDate(from))),
    [from],
  );

  const { data: records, loading, error } = useFirestoreQuery(recordsQuery, mapRecord);

  const totals = useMemo(() => {
    const byType = Object.fromEntries(BLOOD_TYPES.map((t) => [t, 0])) as Record<string, number>;
    for (const r of records) {
      if (!r.counts) continue;
      if (r.bloodType && r.bloodType in byType && typeof r.volumeMl === "number") {
        byType[r.bloodType] += r.volumeMl;
      }
    }
    return byType;
  }, [records]);

  return (
    <Card>
      <CardHeader>
        <CardTitle className="text-base">Collected by blood type</CardTitle>
        <p className="text-xs text-muted-foreground">
          Last {COLLECTION_WINDOW_DAYS} days (the shelf life of red cells) against a target for each type. This is
          collection, not stock in the blood bank.
        </p>
      </CardHeader>
      <CardContent className="space-y-3">
        {error && <p className="text-sm text-destructive">Couldn&apos;t load blood inventory.</p>}
        {!error && loading && <p className="text-sm text-muted-foreground">Loading…</p>}
        {!error && !loading && records.length === 0 && (
          <p className="text-sm text-muted-foreground">No donations in the last {COLLECTION_WINDOW_DAYS} days.</p>
        )}
        {!error &&
          !loading &&
          records.length > 0 &&
          BLOOD_TYPES.map((type) => {
            const vol = totals[type];
            const level = collectionLevel(type, vol);
            const color = collectionLevelColor(level);
            return (
              <div key={type} className="grid grid-cols-[2.5rem_minmax(0,1fr)_7.5rem_6.5rem] items-center gap-3 text-sm">
                <span className="font-semibold">{type}</span>
                <div className="h-1 rounded-full bg-secondary overflow-hidden">
                  <div
                    className="h-full rounded-full"
                    style={{ width: `${collectionPercent(type, vol)}%`, backgroundColor: color }}
                  />
                </div>
                <span className="text-right text-muted-foreground">
                  {vol} / {COLLECTION_TARGET_ML[type]} ml
                </span>
                <span className="inline-flex items-center justify-self-end gap-1.5 rounded-full bg-card px-2.5 py-0.5 text-xs font-medium text-foreground/80 shadow-[inset_0_0_0_1px_rgba(17,17,19,0.12)]">
                  <span className="h-1.5 w-1.5 rounded-full" style={{ backgroundColor: color }} aria-hidden />
                  {level}
                </span>
              </div>
            );
          })}
      </CardContent>
    </Card>
  );
}
