"use client";
import { useState } from "react";
import { correctionTemplate, withdrawNotices, type SentNotice } from "@/lib/data/notifications";
import { formatDateTime } from "@/lib/utils/format";
import { friendlyError } from "@/lib/utils/errors";
import { Button } from "@/components/ui/button";

const FIELD = "rounded-lg border border-input bg-card px-3 py-2 text-sm font-normal";

/**
 * Withdraws one or more notices sent by mistake and sends one correction to
 * everyone who got them. The text starts from a template and can be changed.
 */
export function WithdrawNoticeDialog({ notices, about, onDone, onCancel }: {
  notices: SentNotice[];
  about: { targetType: "appeal" | "event"; targetLabel: string };
  onDone: (result: { withdrawn: number; told: number }) => void;
  onCancel: () => void;
}) {
  const [reason, setReason] = useState("");
  const [text, setText] = useState(() => correctionTemplate(notices));
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const donors = new Set(notices.flatMap((n) => n.userIds ?? [])).size;
  const ready = !busy && reason.trim() !== "" && text.title.trim() !== "" && text.body.trim() !== "";
  const set = (k: keyof typeof text) => (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement>) => setText((t) => ({ ...t, [k]: e.target.value }));

  async function confirm() {
    setBusy(true);
    setError(null);
    try {
      onDone(await withdrawNotices(notices, reason, text, about));
    } catch (err) {
      setError(friendlyError(err, "Could not withdraw the notice."));
      setBusy(false);
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4" role="dialog" aria-modal="true" aria-label="Withdraw and correct">
      <div className="max-h-[90vh] w-full max-w-lg space-y-4 overflow-y-auto rounded-xl border bg-card p-6 shadow-lg">
        <div>
          <h2 className="text-lg font-semibold">{notices.length === 1 ? "Withdraw this notice and send a correction?" : `Withdraw ${notices.length} notices and send a correction?`}</h2>
          <p className="mt-1 text-sm text-muted-foreground">
            In the donor app the notice turns grey and says it was withdrawn. The correction goes to the {donors} {donors === 1 ? "donor" : "donors"} who got it.
          </p>
        </div>
        <ul className="space-y-1 rounded-lg border bg-background px-3 py-2 text-sm">
          {notices.map((n) => (
            <li key={n.id}><span className="font-medium">{n.title}</span><span className="text-muted-foreground"> · {n.sentAt ? formatDateTime(n.sentAt) : "—"} · {n.userIds?.length ?? 0} donors</span></li>
          ))}
        </ul>
        <label className="grid gap-1.5 text-sm font-medium">
          Reason
          <textarea rows={2} value={reason} onChange={(e) => setReason(e.target.value)} placeholder="e.g. Sent for the wrong blood type" className={FIELD} />
        </label>
        <fieldset className="space-y-2">
          <legend className="text-sm font-medium">Correction</legend>
          <input aria-label="Correction title" value={text.title} onChange={set("title")} className={`${FIELD} w-full`} />
          <textarea aria-label="Correction message" rows={3} value={text.body} onChange={set("body")} className={`${FIELD} w-full`} />
          <details className="text-sm">
            <summary className="cursor-pointer text-muted-foreground">Bahasa Melayu</summary>
            <div className="mt-2 space-y-2">
              <input aria-label="Correction title (Malay)" value={text.titleMs} onChange={set("titleMs")} className={`${FIELD} w-full`} />
              <textarea aria-label="Correction message (Malay)" rows={3} value={text.bodyMs} onChange={set("bodyMs")} className={`${FIELD} w-full`} />
            </div>
          </details>
        </fieldset>
        <p className="text-xs text-muted-foreground">Once phones get lock-screen alerts, an alert already shown cannot be taken back; the correction is how donors find out.</p>
        {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
        <div className="flex justify-end gap-2">
          <Button variant="outline" onClick={onCancel} disabled={busy}>Cancel</Button>
          <Button variant="destructive" onClick={confirm} disabled={!ready}>{busy ? "Sending…" : "Withdraw and send correction"}</Button>
        </div>
      </div>
    </div>
  );
}
