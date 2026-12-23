"use client";
import { useMemo } from "react";
import {
  collection,
  query,
  orderBy,
  limit,
  type DocumentData,
  type QueryDocumentSnapshot,
} from "firebase/firestore";
import { formatDistanceToNow } from "date-fns";
import Link from "next/link";
import { ChevronRight } from "lucide-react";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { useUserName } from "@/lib/hooks/use-user-name";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";

/** How many donations the card lists. */
const SHOWN = 5;

interface DonationRecord {
  id: string;
  cancelled: boolean;
  bloodType: string;
  volumeMl: number;
  date: Date;
  location: string;
  userId: string;
}

function mapRecord(doc: QueryDocumentSnapshot<DocumentData>): DonationRecord {
  const data = doc.data();
  const ts = data.donationDate;
  return {
    id: doc.id,
    cancelled: data.status === "cancelled",
    bloodType: (data.bloodType as string | undefined) ?? "-",
    volumeMl: typeof data.volumeMl === "number" ? data.volumeMl : 0,
    date: ts && typeof ts.toDate === "function" ? (ts.toDate() as Date) : new Date(),
    location: (data.location as string | undefined) || (data.eventName as string | undefined) || "",
    userId: (data.userId as string | undefined) ?? "",
  };
}

function DonationRow({ record }: { record: DonationRecord }) {
  const { data: name } = useUserName(record.userId);
  const subtitle = [name ?? "…", record.location].filter(Boolean).join(" · ");

  return (
    <Link
      href={`/donations?record=${record.id}`}
      className="-mx-2 flex items-center gap-3 rounded-lg border-b px-2 py-2.5 transition-colors last:border-0 hover:bg-background focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
    >
      <div className="h-[30px] min-w-[46px] px-2.5 rounded-full grid place-items-center text-sm font-semibold shrink-0 bg-crimson-soft text-crimson">
        {record.bloodType}
      </div>
      <div className="min-w-0 flex-1">
        <p className="text-sm font-medium truncate">
          {record.bloodType} {record.volumeMl} ml
        </p>
        <p className="text-xs text-muted-foreground truncate">{subtitle}</p>
      </div>
      <p className="text-xs text-muted-foreground shrink-0">
        {formatDistanceToNow(record.date, { addSuffix: true })}
      </p>
    </Link>
  );
}

export function RecentDonationsSection() {
  const recordsQuery = useMemo(
    // A few extra, since cancelled records (recorded by mistake) are left out,
    // as they are from every other figure on the dashboard.
    () => query(collection(firestore, "donationRecords"), orderBy("donationDate", "desc"), limit(SHOWN * 3)),
    [],
  );
  const { data: fetched, loading, error } = useFirestoreQuery(recordsQuery, mapRecord);
  const records = useMemo(() => fetched.filter((r) => !r.cancelled).slice(0, SHOWN), [fetched]);

  return (
    <Card>
      <CardHeader className="flex flex-row items-center justify-between space-y-0">
        <CardTitle className="text-base">Recent donations</CardTitle>
        <Link href="/donations" className="inline-flex items-center gap-0.5 text-sm font-medium text-muted-foreground underline-offset-4 hover:text-foreground hover:underline">
          View all<ChevronRight className="h-4 w-4" aria-hidden />
        </Link>
      </CardHeader>
      <CardContent>
        {error && <p className="text-sm text-destructive">Couldn&apos;t load recent donations.</p>}
        {!error && loading && <p className="text-sm text-muted-foreground">Loading…</p>}
        {!error && !loading && records.length === 0 && (
          <p className="text-sm text-muted-foreground">No donations recorded yet.</p>
        )}
        {!error &&
          !loading &&
          records.map((r) => <DonationRow key={r.id} record={r} />)}
      </CardContent>
    </Card>
  );
}
