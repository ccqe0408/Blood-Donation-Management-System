"use client";
import { useState } from "react";
import { AlertTriangle } from "lucide-react";
import { AUDIT_ACTION_LABELS, type AuditAction, type AuditEntry } from "@/lib/data/audit-log";
import { restoreLines } from "@/lib/data/restore";
import { formatDateTime } from "@/lib/utils/format";
import { Button } from "@/components/ui/button";

/**
 * Confirms putting back what an entry changed. Later changes to the same
 * thing are listed first, since restoring would overwrite them.
 */
export function RestoreDialog({ entry, later, names, onConfirm, onCancel }: {
  entry: AuditEntry;
  later: AuditEntry[];
  names: Map<string, string>;
  onConfirm: () => Promise<void>;
  onCancel: () => void;
}) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const lines = restoreLines(entry);

  async function confirm() {
    setBusy(true);
    setError(null);
    try {
      await onConfirm();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not restore.");
      setBusy(false);
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4" role="dialog" aria-modal="true" aria-label="Restore earlier values">
      <div className="max-h-[90vh] w-full max-w-lg space-y-4 overflow-y-auto rounded-xl border bg-card p-6 shadow-lg">
        <div>
          <h2 className="text-lg font-semibold">Restore {entry.targetLabel || "this"} to before this change?</h2>
          <p className="mt-1 text-sm text-muted-foreground">
            {names.get(entry.actorId) ?? "Someone"} · {AUDIT_ACTION_LABELS[entry.action as AuditAction] ?? entry.action}
            {entry.at && ` · ${formatDateTime(entry.at)}`}
          </p>
        </div>

        {later.length > 0 && (
          <div className="flex items-start gap-2.5 rounded-lg border border-[#EBCB9F] bg-[#FFF7EC] px-3 py-2.5 text-sm" role="alert">
            <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-wait" aria-hidden />
            <div>
              <p className="font-medium">{later.length === 1 ? "There is 1 later change" : `There are ${later.length} later changes`} to this.</p>
              <p className="text-muted-foreground">Restoring may overwrite them. Check they were not the right fix first:</p>
              <ul className="mt-1 list-disc pl-5 text-xs text-muted-foreground">
                {later.slice(0, 5).map((o) => (
                  <li key={o.id}>{o.at ? formatDateTime(o.at) : ""} · {names.get(o.actorId) ?? "Someone"} · {AUDIT_ACTION_LABELS[o.action as AuditAction] ?? o.action}</li>
                ))}
                {later.length > 5 && <li>and {later.length - 5} more</li>}
              </ul>
            </div>
          </div>
        )}

        <div>
          <p className="text-sm font-medium">What will be put back</p>
          <ul className="mt-1 space-y-0.5 rounded-lg border bg-background px-3 py-2 text-xs text-muted-foreground">
            {lines.length === 0 ? <li>Nothing differs.</li> : lines.map((l) => <li key={l}>{l}</li>)}
          </ul>
          <p className="mt-2 text-xs text-muted-foreground">The restore is saved as a change of its own in the activity log. Donors are told about a new time or place as for any edit.</p>
        </div>
        {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
        <div className="flex justify-end gap-2">
          <Button variant="outline" onClick={onCancel} disabled={busy}>Cancel</Button>
          <Button onClick={confirm} disabled={busy || lines.length === 0}>{busy ? "Restoring…" : "Restore"}</Button>
        </div>
      </div>
    </div>
  );
}
