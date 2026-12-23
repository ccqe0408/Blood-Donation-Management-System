"use client";
import { useState } from "react";
import { Check } from "lucide-react";
import { Input } from "@/components/ui/input";
import { PopoverButton } from "@/components/ui/popover-button";
import { cn } from "@/lib/utils/cn";

/** One choice in the source filter: a whole group, or one event or appeal. */
export interface SourceOption {
  value: string;
  label: string;
  /** Shorter wording for the button, e.g. "Selayang Blood Drive". */
  short?: string;
  /** Text that typing in the search box looks through. */
  search?: string;
  /** Muted detail that is never cut off, e.g. "6 Dec · EVT-0046". */
  meta?: string;
}

export interface SourceGroups {
  /** All events, all appeals and the appeal types. */
  groups: SourceOption[];
  /** Single events, newest first. */
  events: SourceOption[];
  /** Single appeals, newest first. */
  appeals: SourceOption[];
}

function Option({ option, on, onToggle, indent }: { option: SourceOption; on: boolean; onToggle: () => void; indent?: boolean }) {
  return (
    <button
      type="button"
      role="option"
      aria-selected={on}
      aria-label={option.meta ? `${option.label} · ${option.meta}` : option.label}
      onClick={onToggle}
      className={cn("flex w-full items-center gap-2.5 rounded-md px-2.5 py-1.5 text-left text-sm hover:bg-secondary", indent && "pl-8")}
    >
      <span className={cn("grid h-4 w-4 shrink-0 place-items-center rounded border", on ? "border-foreground bg-foreground text-background" : "border-input")} aria-hidden>
        {on && <Check className="h-3 w-3" strokeWidth={3} />}
      </span>
      <span className="min-w-0 flex-1 truncate">{option.label}</span>
      {option.meta && <span className="shrink-0 text-xs tabular-nums text-muted-foreground">{option.meta}</span>}
    </button>
  );
}

/**
 * Where donations were given, in one grouped multi-select: every event, every
 * appeal (or one appeal type), or particular events and appeals found by typing.
 */
export function SourceFilter({ options, value, onChange }: { options: SourceGroups; value: string[]; onChange: (value: string[]) => void }) {
  const [text, setText] = useState("");
  const all = [...options.groups, ...options.events, ...options.appeals];
  const chosen = all.filter((o) => value.includes(o.value));
  const summary = chosen.length === 0 ? "All sources" : chosen.length <= 2 ? chosen.map((o) => o.short ?? o.label).join(", ") : `${chosen.length} sources`;
  const toggle = (v: string) => onChange(value.includes(v) ? value.filter((x) => x !== v) : [...value, v]);
  const q = text.trim().toLowerCase();
  const find = (list: SourceOption[]) => (q ? list.filter((o) => (o.search ?? o.label).toLowerCase().includes(q)) : list);
  const events = find(options.events);
  const appeals = find(options.appeals);
  const heading = "px-2.5 pb-1 pt-2 text-xs font-medium text-muted-foreground";

  return (
    <PopoverButton label={`Source: ${summary}`} summary={summary} active={chosen.length > 0} align="right" panelClassName="w-[26rem] max-w-[calc(100vw-2rem)]">
      {() => (
        <div role="listbox" aria-multiselectable aria-label="Source">
          {options.groups.map((o) => (
            <Option key={o.value} option={o} on={value.includes(o.value)} onToggle={() => toggle(o.value)} indent={o.value.startsWith("type:")} />
          ))}
          <div className="mt-1 border-t px-1.5 pt-2">
            <Input aria-label="Find an event or appeal" placeholder="Find an event or appeal: name, place or number" value={text} onChange={(e) => setText(e.target.value)} />
          </div>
          <div className="max-h-72 overflow-y-auto">
            <p className={heading}>Events</p>
            {events.length === 0 && <p className="px-2.5 py-1 text-xs text-muted-foreground">No events match.</p>}
            {events.map((o) => <Option key={o.value} option={o} on={value.includes(o.value)} onToggle={() => toggle(o.value)} />)}
            <p className={heading}>Appeals</p>
            {appeals.length === 0 && <p className="px-2.5 py-1 text-xs text-muted-foreground">No appeals match.</p>}
            {appeals.map((o) => <Option key={o.value} option={o} on={value.includes(o.value)} onToggle={() => toggle(o.value)} />)}
          </div>
          {chosen.length > 0 && (
            <button type="button" onClick={() => onChange([])} className="mt-1 w-full border-t px-2.5 pb-1 pt-2 text-left text-xs text-muted-foreground hover:text-foreground">
              Clear selection
            </button>
          )}
        </div>
      )}
    </PopoverButton>
  );
}
