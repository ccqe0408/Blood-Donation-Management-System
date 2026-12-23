"use client";
import { useMemo } from "react";
import { collection } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { openReportsQuery, reportFromDoc, reportOwner, type DonationReport } from "@/lib/data/donation-reports";
import { donationFromDoc, type DonationRecord } from "@/lib/data/donations";

export interface OpenReport {
  report: DonationReport;
  record: DonationRecord | undefined;
  /** The admin who should answer it; "" when no one is known. */
  ownerId: string;
}

const ownerOf = (d: { id: string; data: () => Record<string, unknown> }) =>
  [d.id, String(d.data().ownerId || d.data().createdBy || "")] as const;

/** Unanswered donor reports with their record and who should answer each. */
export function useOpenReports(): { data: OpenReport[]; loading: boolean; error: Error | null } {
  const reportsQuery = useMemo(() => openReportsQuery(), []);
  const recordsQuery = useMemo(() => collection(firestore, "donationRecords"), []);
  const usersQuery = useMemo(() => collection(firestore, "users"), []);
  const eventsQuery = useMemo(() => collection(firestore, "events"), []);
  const appealsQuery = useMemo(() => collection(firestore, "emergencyAppeals"), []);
  const reports = useFirestoreQuery(reportsQuery, (d) => reportFromDoc(d.id, d.data()));
  // Nothing else is read while there are no reports, which is most of the time.
  const any = reports.data.length > 0;
  const records = useFirestoreQuery(any ? recordsQuery : null, (d) => ({ id: d.id, data: d.data() }));
  const users = useFirestoreQuery(
    any ? usersQuery : null,
    (d) => [d.id, { fullName: d.data().fullName ?? "", bloodNo: d.data().bloodNo ?? "" }] as const,
  );
  const events = useFirestoreQuery(any ? eventsQuery : null, ownerOf);
  const appeals = useFirestoreQuery(any ? appealsQuery : null, ownerOf);

  const data = useMemo(() => {
    const donors = new Map(users.data);
    const byId = new Map(records.data.map((r) => [r.id, r.data]));
    const owners = { events: new Map(events.data), appeals: new Map(appeals.data) };
    return reports.data.map((report) => {
      const stored = byId.get(report.id);
      const record = stored ? donationFromDoc(report.id, stored, donors) : undefined;
      return { report, record, ownerId: reportOwner(report, record, owners) };
    });
  }, [reports.data, records.data, users.data, events.data, appeals.data]);

  return {
    data,
    loading: reports.loading || (any && (records.loading || users.loading || events.loading || appeals.loading)),
    error: reports.error ?? records.error ?? users.error ?? events.error ?? appeals.error,
  };
}
