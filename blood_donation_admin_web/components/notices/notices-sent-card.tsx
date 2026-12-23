"use client";
import { useMemo, useState } from "react";
import { collection } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { useSentNotices } from "@/lib/hooks/use-sent-notices";
import { adminFromDoc } from "@/lib/data/admins";
import { withdrawProblem, type SentNotice } from "@/lib/data/notifications";
import { formatDateTime } from "@/lib/utils/format";
import { friendlyError } from "@/lib/utils/errors";
import { Button } from "@/components/ui/button";
import { StatusBadge } from "@/components/ui/page-header";
import { WithdrawNoticeDialog } from "@/components/notices/withdraw-notice-dialog";

/**
 * Every notice sent about this appeal or event: when, by whom, to how many,
 * and whether it was withdrawn. The owner and super admins can withdraw one
 * sent by mistake and send a correction.
 */
export function NoticesSentCard({ relatedId, about, canWithdraw, withdrawAll, onWithdrawAllHandled, className }: {
  relatedId: string;
  about: { targetType: "appeal" | "event"; targetLabel: string };
  canWithdraw: boolean;
  /** Opens the dialog for every open alert at once (after closing an appeal sent by mistake). */
  withdrawAll?: boolean;
  onWithdrawAllHandled?: () => void;
  className?: string;
}) {
  const notices = useSentNotices(relatedId);
  const adminsQuery = useMemo(() => collection(firestore, "admins"), []);
  const admins = useFirestoreQuery(adminsQuery, (d) => adminFromDoc(d.id, d.data()));
  const names = useMemo(() => new Map(admins.data.map((a) => [a.id, a.fullName || a.email])), [admins.data]);
  const [picked, setPicked] = useState<SentNotice[] | null>(null);
  const [message, setMessage] = useState<string | null>(null);

  const open = notices.data.filter((n) => withdrawProblem(n) === null);
  const dialogFor = picked ?? (withdrawAll && canWithdraw && open.length > 0 ? open.filter((n) => n.type.startsWith("emergency")) : null);
  const corrections = new Map(notices.data.filter((n) => n.correctionOf).map((n) => [n.id, n]));

  return (
    <section className={className} aria-label="Notices sent">
      <div className="flex items-baseline justify-between gap-2">
        <p className="font-semibold">Notices sent ({notices.data.length})</p>
      </div>
      {message && <p className="mt-2 rounded-md border bg-secondary px-3 py-2 text-sm" role="status">{message}</p>}
      {notices.loading && <p className="mt-2 text-sm text-muted-foreground">Loading…</p>}
      {notices.error && <p className="mt-2 text-sm text-destructive">Could not load the notices: {friendlyError(notices.error)}</p>}
      {!notices.loading && !notices.error && notices.data.length === 0 && <p className="mt-2 text-sm text-muted-foreground">No notices have been sent about this yet.</p>}
      <ul className="mt-2 divide-y text-sm">
        {notices.data.map((n) => {
          const problem = withdrawProblem(n);
          return (
            <li key={n.id} className="flex items-start justify-between gap-3 py-2">
              <div className="min-w-0">
                <p className={n.withdrawn ? "text-muted-foreground line-through" : "font-medium"}>{n.title || "(no title)"}</p>
                <p className="text-xs text-muted-foreground">
                  {n.sentAt ? formatDateTime(n.sentAt) : "—"}
                  {n.sentBy && ` · ${names.get(n.sentBy) ?? "Unknown admin"}`}
                  {n.userIds && ` · ${n.userIds.length} ${n.userIds.length === 1 ? "donor" : "donors"}`}
                </p>
                {n.correctionOf && <p className="mt-0.5"><StatusBadge tone="info">Correction</StatusBadge></p>}
                {n.withdrawn && (
                  <p className="mt-0.5 text-xs text-muted-foreground">
                    Withdrawn{n.withdrawnAt ? ` ${formatDateTime(n.withdrawnAt)}` : ""}{n.withdrawReason ? `: ${n.withdrawReason}` : ""}
                    {n.correctionId && corrections.get(n.correctionId) ? ` · correction "${corrections.get(n.correctionId)!.title}"` : ""}
                  </p>
                )}
              </div>
              {canWithdraw && !n.withdrawn && !n.correctionOf && (
                <Button size="sm" variant="outline" className="shrink-0" disabled={problem !== null} title={problem ?? undefined}
                  onClick={() => { setMessage(null); setPicked([n]); }}>
                  Withdraw…
                </Button>
              )}
            </li>
          );
        })}
      </ul>
      {dialogFor && dialogFor.length > 0 && (
        <WithdrawNoticeDialog
          notices={dialogFor}
          about={about}
          onCancel={() => { setPicked(null); onWithdrawAllHandled?.(); }}
          onDone={({ withdrawn, told }) => {
            setPicked(null);
            onWithdrawAllHandled?.();
            setMessage(`${withdrawn === 1 ? "Notice" : `${withdrawn} notices`} withdrawn. The correction went to ${told} ${told === 1 ? "donor" : "donors"}.`);
          }}
        />
      )}
    </section>
  );
}
