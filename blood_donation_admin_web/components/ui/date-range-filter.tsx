"use client";
import { Check } from "lucide-react";
import { Input } from "@/components/ui/input";
import { PopoverButton } from "@/components/ui/popover-button";
import { RANGE_LABELS, rangeLabel, rangePreset, type DateRangeValue, type RangePreset } from "@/lib/dashboard/date-ranges";
import { cn } from "@/lib/utils/cn";

/**
 * One date range filter for every list: quick choices such as Today or This
 * month, and a custom range whose two date boxes appear only when chosen.
 */
export function DateRangeFilter({
  label,
  presets,
  value,
  onChange,
  anyLabel = RANGE_LABELS[""],
  labels = {},
}: {
  /** Accessible name, e.g. "Donation date". */
  label: string;
  /** The quick choices offered, in order; "Any time" and "Custom range" are always there. */
  presets: Exclude<RangePreset, "" | "custom">[];
  value: DateRangeValue;
  onChange: (value: DateRangeValue) => void;
  /** What "any time" reads as on this list, e.g. "Any deadline". */
  anyLabel?: string;
  /** Wording for presets on this list, e.g. { next3: "Due in 3 days" }. */
  labels?: Partial<Record<RangePreset, string>>;
}) {
  const preset = rangePreset(value);
  const name = (p: RangePreset) => labels[p] ?? (p === "" ? anyLabel : RANGE_LABELS[p]);
  const summary = preset === "custom" ? rangeLabel(value) : name(preset);
  const choices: RangePreset[] = ["", ...presets, "custom"];

  return (
    <PopoverButton label={`${label}: ${summary}`} summary={summary} active={preset !== ""}>
      {(close) => (
        <div role="radiogroup" aria-label={label} className="w-60">
          {choices.map((p) => (
            <button
              key={p || "any"}
              type="button"
              role="radio"
              aria-checked={preset === p}
              onClick={() => {
                if (p === "custom") onChange({ range: "custom", from: value.from, to: value.to });
                else { onChange({ range: p, from: "", to: "" }); close(); }
              }}
              className="flex w-full items-center gap-2.5 rounded-md px-2.5 py-1.5 text-left text-sm hover:bg-secondary"
            >
              <Check className={cn("h-4 w-4 shrink-0", preset === p ? "opacity-100" : "opacity-0")} aria-hidden />
              {name(p)}
            </button>
          ))}
          {preset === "custom" && (
            <div className="mt-1 grid gap-2 border-t px-2.5 pb-1.5 pt-2.5">
              <label className="grid gap-1 text-xs text-muted-foreground">
                From
                <Input type="date" aria-label={`${label} from`} value={value.from} max={value.to || undefined}
                  onChange={(e) => onChange({ range: "custom", from: e.target.value, to: value.to })} />
              </label>
              <label className="grid gap-1 text-xs text-muted-foreground">
                To
                <Input type="date" aria-label={`${label} to`} value={value.to} min={value.from || undefined}
                  onChange={(e) => onChange({ range: "custom", from: value.from, to: e.target.value })} />
              </label>
            </div>
          )}
        </div>
      )}
    </PopoverButton>
  );
}
