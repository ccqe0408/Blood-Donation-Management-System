"use client";
import { useState } from "react";
import { Button } from "@/components/ui/button";

export const CLOSE_REASONS = {
  enough: "Enough blood collected",
  not_needed: "No longer needed",
  mistake: "Sent by mistake",
  other: "Other",
} as const;
export type CloseReason = keyof typeof CLOSE_REASONS;

/**
 * Closing an appeal, with why (kept in the activity log). "Sent by mistake"
 * goes on to offer withdrawing its alerts and sending a correction.
 */
export function CloseAppealDialog({ onConfirm, onCancel }: {
  onConfirm: (reason: CloseReason, note: string) => void;
  onCancel: () => void;
}) {
  const [reason, setReason] = useState<CloseReason | "">("");
  const [note, setNote] = useState("");
  const ready = reason !== "" && (reason !== "other" || note.trim() !== "");
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4" role="dialog" aria-modal="true" aria-label="Close this appeal">
      <div className="w-full max-w-md space-y-4 rounded-xl border bg-card p-6 shadow-lg">
        <div>
          <h2 className="text-lg font-semibold">Close this appeal?</h2>
          <p className="mt-1 text-sm text-muted-foreground">Donors will no longer see it, and those who pledged will be told they need not come.</p>
        </div>
        <fieldset className="space-y-1.5">
          <legend className="mb-1 text-sm font-medium">Why</legend>
          {(Object.keys(CLOSE_REASONS) as CloseReason[]).map((r) => (
            <label key={r} className="flex items-center gap-2 text-sm">
              <input type="radio" name="close-reason" value={r} checked={reason === r} onChange={() => setReason(r)} />
              {CLOSE_REASONS[r]}
            </label>
          ))}
        </fieldset>
        {reason === "mistake" && (
          <p className="rounded-md border bg-secondary px-3 py-2 text-sm">Next you can withdraw the alerts that went out and send donors a correction.</p>
        )}
        <label className="grid gap-1.5 text-sm font-medium">
          Note{reason !== "other" && <span className="text-xs font-normal text-muted-foreground"> (optional)</span>}
          <textarea rows={2} value={note} onChange={(e) => setNote(e.target.value)} className="rounded-lg border border-input bg-card px-3 py-2 text-sm font-normal" />
        </label>
        <div className="flex justify-end gap-2">
          <Button variant="outline" onClick={onCancel}>Keep open</Button>
          <Button variant="destructive" disabled={!ready} onClick={() => reason && onConfirm(reason, note)}>Close appeal</Button>
        </div>
      </div>
    </div>
  );
}
