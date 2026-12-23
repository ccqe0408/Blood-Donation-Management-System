"use client";
import { useSentNotices } from "@/lib/hooks/use-sent-notices";
import { withdrawProblem, type SentNotice } from "@/lib/data/notifications";
import type { AuditEntry } from "@/lib/data/audit-log";
import { Button } from "@/components/ui/button";
import { WithdrawNoticeDialog } from "@/components/notices/withdraw-notice-dialog";

/** Actions that send donors a notice about an appeal or event. */
export const SENDING_ACTIONS = new Set(["appeal.create", "appeal.resend", "appeal.edit", "appeal.close", "event.create", "event.edit", "event.cancel"]);

/** The notices an entry's action sent: about the same thing, within ten minutes after it. */
export function noticesFromEntry(e: Pick<AuditEntry, "at">, notices: SentNotice[]): SentNotice[] {
  if (!e.at) return [];
  const at = new Date(e.at).getTime();
  return notices.filter((n) => {
    if (!n.sentAt || n.correctionOf) return false;
    const t = new Date(n.sentAt).getTime();
    return t >= at - 60_000 && t <= at + 10 * 60_000;
  });
}

/**
 * From the activity log (e.g. after an account was misused): withdraws what a
 * logged action sent, with a correction.
 */
export function WithdrawFromLog({ entry, onDone, onCancel }: {
  entry: AuditEntry;
  onDone: (message: string) => void;
  onCancel: () => void;
}) {
  const notices = useSentNotices(entry.targetId);
  const sent = noticesFromEntry(entry, notices.data);
  const open = sent.filter((n) => withdrawProblem(n) === null);

  if (notices.loading || open.length === 0) {
    return (
      <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4" role="dialog" aria-modal="true" aria-label="Withdraw notice">
        <div className="w-full max-w-md space-y-4 rounded-xl border bg-card p-6 shadow-lg">
          <p className="text-sm">
            {notices.loading ? "Looking for the notice…"
              : notices.error ? "Could not load the notices."
              : sent.length > 0 ? (sent.every((n) => n.withdrawn) ? "What this sent has already been withdrawn." : withdrawProblem(sent[0]))
              : "This action sent no notice that can be withdrawn."}
          </p>
          <div className="flex justify-end"><Button variant="outline" onClick={onCancel}>Close</Button></div>
        </div>
      </div>
    );
  }
  return (
    <WithdrawNoticeDialog
      notices={open}
      about={{ targetType: entry.targetType === "event" ? "event" : "appeal", targetLabel: entry.targetLabel }}
      onCancel={onCancel}
      onDone={({ withdrawn, told }) => onDone(`${withdrawn === 1 ? "Notice" : `${withdrawn} notices`} withdrawn. The correction went to ${told} ${told === 1 ? "donor" : "donors"}.`)}
    />
  );
}
