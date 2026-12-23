"use client";
import { useState } from "react";
import { Button } from "@/components/ui/button";

/**
 * A dialog for an action that must say why: the reason goes into the activity
 * log (and, where stated, to the donor). The confirm button stays off until a
 * reason is written. [children] holds any other fields, such as a blood type.
 */
export function ReasonDialog({
  title,
  description,
  confirmLabel,
  reasonLabel = "Reason",
  reasonPlaceholder,
  reasonOptional = false,
  destructive,
  canConfirm = true,
  children,
  onConfirm,
  onCancel,
}: {
  title: string;
  description: React.ReactNode;
  confirmLabel: string;
  reasonLabel?: string;
  reasonPlaceholder?: string;
  /** For actions where a reason helps but is not required. */
  reasonOptional?: boolean;
  destructive?: boolean;
  /** Further conditions on the other fields. */
  canConfirm?: boolean;
  children?: React.ReactNode;
  onConfirm: (reason: string) => Promise<void>;
  onCancel: () => void;
}) {
  const [reason, setReason] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const ready = canConfirm && (reasonOptional || reason.trim() !== "") && !busy;

  async function confirm() {
    setBusy(true);
    setError(null);
    try {
      await onConfirm(reason.trim());
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not save. Try again.");
      setBusy(false);
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4" role="dialog" aria-modal="true" aria-label={title}>
      <div className="w-full max-w-md rounded-xl border bg-card p-6 shadow-lg">
        <h2 className="text-lg font-semibold">{title}</h2>
        <div className="mt-2 text-sm text-muted-foreground">{description}</div>
        {children && <div className="mt-4 space-y-3">{children}</div>}
        <label className="mt-4 grid gap-1.5 text-sm font-medium">
          {reasonLabel}{reasonOptional && <span className="text-xs font-normal text-muted-foreground"> (optional)</span>}
          <textarea
            value={reason}
            onChange={(e) => setReason(e.target.value)}
            placeholder={reasonPlaceholder}
            rows={3}
            className="rounded-lg border border-input bg-card px-3 py-2 text-sm font-normal shadow-[0_1px_2px_rgba(17,17,19,0.04)] focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
          />
        </label>
        {error && <p className="mt-3 text-sm text-destructive" role="alert">{error}</p>}
        <div className="mt-6 flex justify-end gap-2">
          <Button variant="outline" onClick={onCancel} disabled={busy}>Cancel</Button>
          <Button variant={destructive ? "destructive" : "default"} onClick={confirm} disabled={!ready}>
            {busy ? "Saving…" : confirmLabel}
          </Button>
        </div>
      </div>
    </div>
  );
}
