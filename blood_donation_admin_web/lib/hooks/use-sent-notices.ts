"use client";
import { useMemo } from "react";
import { collection, query, where } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { sentNoticeFrom, type SentNotice } from "@/lib/data/notifications";

/** Every notice sent about an appeal or event, newest first, with who got it where known. */
export function useSentNotices(relatedId: string | null): { data: SentNotice[]; loading: boolean; error: Error | null } {
  const sharedQuery = useMemo(() => query(collection(firestore, "notifications"), where("relatedId", "==", relatedId ?? "-")), [relatedId]);
  const recipientsQuery = useMemo(() => query(collection(firestore, "notificationRecipients"), where("relatedId", "==", relatedId ?? "-")), [relatedId]);
  const shared = useFirestoreQuery(sharedQuery, (d) => ({ id: d.id, data: d.data() }));
  const recipients = useFirestoreQuery(recipientsQuery, (d) => ({ id: d.id, data: d.data() }));
  const data = useMemo(() => {
    const byId = new Map(recipients.data.map((r) => [r.id, r.data]));
    return shared.data
      .map((s) => sentNoticeFrom(s.id, s.data, byId.get(s.id) ?? null))
      .sort((a, b) => (b.sentAt ?? "9").localeCompare(a.sentAt ?? "9"));
  }, [shared.data, recipients.data]);
  return { data, loading: shared.loading || recipients.loading, error: (shared.error ?? recipients.error) as Error | null };
}
