"use client";
import { useEffect, useId, useRef, useState } from "react";
import { Check, ChevronDown } from "lucide-react";
import { cn } from "@/lib/utils/cn";

/**
 * A filter dropdown where several values can be ticked at once. With nothing
 * ticked it reads "All …" and filters nothing; with one or two it names them,
 * with more it gives the count.
 */
export function MultiSelect({
  label,
  allLabel,
  noun,
  options,
  value,
  onChange,
  align = "right",
}: {
  /** Which edge the list lines up with; "right" for filters at the right of the page. */
  align?: "left" | "right";
  /** Accessible name, e.g. "Blood type". */
  label: string;
  /** Shown when nothing is ticked, e.g. "All blood types". */
  allLabel: string;
  /** Plural for the count, e.g. "blood types". */
  noun: string;
  options: { value: string; label: string }[];
  value: string[];
  onChange: (value: string[]) => void;
}) {
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  const listId = useId();

  useEffect(() => {
    if (!open) return;
    const close = (e: MouseEvent) => { if (!ref.current?.contains(e.target as Node)) setOpen(false); };
    const esc = (e: KeyboardEvent) => { if (e.key === "Escape") setOpen(false); };
    document.addEventListener("mousedown", close);
    document.addEventListener("keydown", esc);
    return () => { document.removeEventListener("mousedown", close); document.removeEventListener("keydown", esc); };
  }, [open]);

  const chosen = options.filter((o) => value.includes(o.value));
  const summary = chosen.length === 0 ? allLabel : chosen.length <= 2 ? chosen.map((o) => o.label).join(", ") : `${chosen.length} ${noun}`;
  // Keep the options' own order however they were ticked.
  const toggle = (v: string) => onChange(options.map((o) => o.value).filter((o) => (o === v ? !value.includes(v) : value.includes(o))));

  return (
    <div ref={ref} className="relative">
      <button
        type="button"
        aria-label={`${label}: ${summary}`}
        aria-haspopup="listbox"
        aria-expanded={open}
        aria-controls={listId}
        onClick={() => setOpen((o) => !o)}
        className={cn(
          "flex h-9 items-center gap-2 rounded-lg border border-input bg-card px-3 text-sm shadow-[0_1px_2px_rgba(17,17,19,0.04)]",
          chosen.length > 0 && "border-foreground/30 font-medium",
        )}
      >
        <span className="whitespace-nowrap">{summary}</span>
        <ChevronDown className="h-4 w-4 opacity-60" aria-hidden />
      </button>
      {open && (
        <div id={listId} role="listbox" aria-multiselectable aria-label={label} className={cn("absolute z-30 mt-1.5 min-w-48 max-w-[calc(100vw-2rem)]", align === "right" ? "right-0" : "left-0", " rounded-lg border bg-popover p-1 shadow-float")}>
          {options.map((o) => {
            const on = value.includes(o.value);
            return (
              <button
                key={o.value}
                type="button"
                role="option"
                aria-selected={on}
                onClick={() => toggle(o.value)}
                className="flex w-full items-center gap-2.5 rounded-md px-2.5 py-1.5 text-left text-sm hover:bg-secondary"
              >
                <span className={cn("grid h-4 w-4 shrink-0 place-items-center rounded border", on ? "border-foreground bg-foreground text-background" : "border-input")} aria-hidden>
                  {on && <Check className="h-3 w-3" strokeWidth={3} />}
                </span>
                {o.label}
              </button>
            );
          })}
          {chosen.length > 0 && (
            <button type="button" onClick={() => onChange([])} className="mt-1 w-full border-t px-2.5 pb-1 pt-2 text-left text-xs text-muted-foreground hover:text-foreground">
              Clear selection
            </button>
          )}
        </div>
      )}
    </div>
  );
}
