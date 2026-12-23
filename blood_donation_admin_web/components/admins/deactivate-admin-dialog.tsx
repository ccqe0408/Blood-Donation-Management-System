"use client";
import { useState } from "react";
import type { AdminRecord } from "@/lib/data/admins";
import type { Owned } from "@/lib/data/owners";
import { Button } from "@/components/ui/button";

/**
 * Switching an admin account off, or back on. Off needs a reason (e.g. "Left
 * the blood bank") and, first, a new owner for the events, appeals and donor reports this
 * person still looks after, so nothing is left with no one.
 */
export function DeactivateAdminDialog({
  admin, owned, others, onConfirm, onCancel,
}: {
  admin: AdminRecord;
  /** Running events, open appeals and unanswered donor reports this admin owns. */
  owned: Owned[];
  /** Who they can be handed to. */
  others: AdminRecord[];
  onConfirm: (input: { reason: string; handTo: string | null }) => Promise<void>;
  onCancel: () => void;
}) {
  const turningOff = admin.active;
  const [reason, setReason] = useState("");
  const [handTo, setHandTo] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const needsHandover = turningOff && owned.length > 0;
  const ready = !busy && (!turningOff || reason.trim() !== "") && (!needsHandover || handTo !== "");
  const events = owned.filter((o) => o.kind === "event");
  const appeals = owned.filter((o) => o.kind === "appeal");
  const reports = owned.filter((o) => o.kind === "report");

  async function confirm() {
    setBusy(true);
    setError(null);
    try {
      await onConfirm({ reason: reason.trim(), handTo: needsHandover ? handTo : null });
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not save.");
      setBusy(false);
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4" role="dialog" aria-modal="true" aria-label={turningOff ? "Switch account off" : "Switch account on"}>
      <div className="max-h-[90vh] w-full max-w-lg space-y-4 overflow-y-auto rounded-xl border bg-card p-6 shadow-lg">
        <h2 className="text-lg font-semibold">{turningOff ? `Switch off ${admin.fullName}'s account?` : `Switch ${admin.fullName}'s account back on?`}</h2>
        <p className="text-sm text-muted-foreground">
          {turningOff
            ? "They are signed out at once and can no longer sign in to the console or the admin app. Their records and history stay."
            : "They can sign in again with their own password."}
        </p>

        {needsHandover && (
          <div className="space-y-2 rounded-lg border bg-background p-3">
            <p className="text-sm font-medium">
              {admin.fullName} looks after {[events.length && `${events.length} running event${events.length === 1 ? "" : "s"}`, appeals.length && `${appeals.length} open appeal${appeals.length === 1 ? "" : "s"}`, reports.length && `${reports.length} unanswered donor report${reports.length === 1 ? "" : "s"}`].filter(Boolean).join(", ")}. Hand them over first:
            </p>
            <ul className="max-h-36 list-disc space-y-0.5 overflow-y-auto pl-5 text-sm text-muted-foreground">
              {owned.map((o) => <li key={`${o.kind}-${o.id}`}>{o.label}</li>)}
            </ul>
            <label className="grid gap-1.5 text-sm font-medium">
              Hand them to
              <select value={handTo} onChange={(e) => setHandTo(e.target.value)} className="h-9 rounded-lg border border-input bg-card px-3 text-sm font-normal">
                <option value="">Choose an admin…</option>
                {others.map((a) => <option key={a.id} value={a.id}>{a.fullName || a.email}</option>)}
              </select>
            </label>
          </div>
        )}

        <label className="grid gap-1.5 text-sm font-medium">
          Reason{!turningOff && <span className="text-xs font-normal text-muted-foreground"> (optional)</span>}
          <textarea
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            rows={2}
            placeholder={turningOff ? "e.g. Left the blood bank; handed over to Siti" : "e.g. Back from leave"}
            className="rounded-lg border border-input bg-card px-3 py-2 text-sm font-normal"
          />
        </label>
        {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
        <div className="flex justify-end gap-2">
          <Button variant="outline" onClick={onCancel} disabled={busy}>Cancel</Button>
          <Button variant={turningOff ? "destructive" : "default"} onClick={confirm} disabled={!ready}>
            {busy ? "Saving…" : turningOff ? (needsHandover ? `Hand over ${owned.length} and switch off` : "Switch off") : "Switch on"}
          </Button>
        </div>
      </div>
    </div>
  );
}
