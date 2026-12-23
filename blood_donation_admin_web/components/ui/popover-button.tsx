"use client";
import { useEffect, useId, useRef, useState } from "react";
import { ChevronDown } from "lucide-react";
import { cn } from "@/lib/utils/cn";

/** A filter button that opens a panel below it; closes on Escape or a click outside. */
export function PopoverButton({
  label,
  summary,
  active,
  children,
  align = "right",
  panelClassName,
}: {
  /** Accessible name of the button, e.g. "Donation date". */
  label: string;
  /** What the button says. */
  summary: React.ReactNode;
  /** Whether the filter is set, which makes the button stand out. */
  active?: boolean;
  children: (close: () => void) => React.ReactNode;
  align?: "left" | "right";
  panelClassName?: string;
}) {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  const panelId = useId();

  useEffect(() => {
    if (!open) return;
    const close = (e: MouseEvent) => { if (!ref.current?.contains(e.target as Node)) setOpen(false); };
    const esc = (e: KeyboardEvent) => { if (e.key === "Escape") setOpen(false); };
    document.addEventListener("mousedown", close);
    document.addEventListener("keydown", esc);
    return () => { document.removeEventListener("mousedown", close); document.removeEventListener("keydown", esc); };
  }, [open]);

  return (
    <div ref={ref} className="relative">
      <button
        type="button"
        aria-label={label}
        aria-expanded={open}
        aria-controls={panelId}
        onClick={() => setOpen((o) => !o)}
        className={cn(
          "flex h-9 items-center gap-2 rounded-lg border border-input bg-card px-3 text-sm shadow-[0_1px_2px_rgba(17,17,19,0.04)]",
          active && "border-foreground/30 font-medium",
        )}
      >
        <span className="whitespace-nowrap">{summary}</span>
        <ChevronDown className="h-4 w-4 opacity-60" aria-hidden />
      </button>
      {open && (
        <div
          id={panelId}
          className={cn(
            "absolute z-30 mt-1.5 min-w-48 rounded-lg border bg-popover p-1 shadow-float",
            align === "right" ? "right-0" : "left-0",
            panelClassName,
          )}
        >
          {children(() => setOpen(false))}
        </div>
      )}
    </div>
  );
}
