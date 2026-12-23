"use client";
import { useEffect, useRef } from "react";
import { Send } from "lucide-react";
import { Button } from "@/components/ui/button";

export interface SendSummaryRow {
  label: string;
  value: React.ReactNode;
}

interface SendConfirmDialogProps {
  open: boolean;
  title: string;
  rows: SendSummaryRow[];
  /** Who will be told, e.g. "About 42 donors will be notified." */
  audience: string;
  /** Something to look at first, e.g. a clash with another appeal or event. */
  warning?: React.ReactNode;
  /** Extra content under the details, such as a small map. */
  children?: React.ReactNode;
  sending?: boolean;
  confirmLabel?: string;
  /** The button that closes it without sending; "Back to edit" from a form. */
  backLabel?: string;
  onBack: () => void;
  onConfirm: () => void;
}

/**
 * The last look before an action that notifies donors and cannot be taken
 * back: every detail, how many people will hear about it, then send.
 */
export function SendConfirmDialog(props: SendConfirmDialogProps) {
  const { open, onBack } = props;
  const backRef = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    if (!open) return;
    backRef.current?.focus();
    const onKey = (e: KeyboardEvent) => { if (e.key === "Escape") onBack(); };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [open, onBack]);

  if (!open) return null;
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4">
      <div
        role="dialog"
        aria-modal="true"
        aria-labelledby="send-confirm-title"
        className="flex max-h-[calc(100vh-2rem)] w-full max-w-lg flex-col rounded-xl border bg-card shadow-lg"
      >
        <div className="border-b px-6 py-4">
          <h2 id="send-confirm-title" className="text-lg font-semibold">{props.title}</h2>
          <p className="mt-1 text-sm text-muted-foreground">Check the details. Donors are notified as soon as you confirm.</p>
        </div>
        <div className="min-h-0 flex-1 space-y-4 overflow-y-auto px-6 py-4">
          {props.warning && (
            <div role="alert" className="rounded-lg border border-[#EBCB9F] bg-[#FFF7EC] px-3 py-2.5 text-sm text-wait">{props.warning}</div>
          )}
          <dl className="grid grid-cols-[minmax(0,9rem)_minmax(0,1fr)] gap-x-4 gap-y-2 text-sm">
            {props.rows.map((r) => (
              <div key={r.label} className="contents">
                <dt className="text-muted-foreground">{r.label}</dt>
                <dd className="min-w-0 break-words">{r.value}</dd>
              </div>
            ))}
          </dl>
          {props.children}
        </div>
        <div className="space-y-3 border-t px-6 py-4">
          <p className="flex items-center gap-2 text-sm font-medium">
            <Send className="h-4 w-4 shrink-0" strokeWidth={1.6} aria-hidden />
            {props.audience}
          </p>
          <div className="flex flex-col-reverse gap-2 sm:flex-row sm:justify-end">
            <Button ref={backRef} variant="outline" onClick={onBack} disabled={props.sending}>{props.backLabel ?? "Back to edit"}</Button>
            <Button onClick={props.onConfirm} disabled={props.sending}>
              {props.sending ? "Sending…" : props.confirmLabel ?? "Confirm and send"}
            </Button>
          </div>
        </div>
      </div>
    </div>
  );
}
