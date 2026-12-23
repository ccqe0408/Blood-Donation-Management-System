"use client";
import { Search } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";

/**
 * The same toolbar on every list page. First row: status tabs on the left,
 * how many results on the right. Second row: the search box takes the space
 * left, the filters sit together on the right, and Clear comes last when a
 * filter is on. On a narrow window the filters wrap and the search stays full width.
 */
export function ListToolbar({
  tabs,
  extra,
  count,
  search,
  filters,
  canClear,
  onClear,
}: {
  tabs?: React.ReactNode;
  /** Beside the tabs, e.g. a "Needs attention" shortcut. */
  extra?: React.ReactNode;
  /** e.g. "38 events". */
  count: React.ReactNode;
  search: { label: string; placeholder: string; value: string; onChange: (value: string) => void };
  filters: React.ReactNode;
  canClear: boolean;
  onClear: () => void;
}) {
  return (
    <div className="space-y-3">
      <div className="flex flex-wrap items-center gap-3">
        {tabs}
        {extra}
        <span className="ml-auto text-sm text-muted-foreground" aria-live="polite">{count}</span>
      </div>
      <div className="flex flex-wrap items-center gap-2">
        <div className="relative min-w-[16rem] flex-1">
          <Search className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" aria-hidden />
          <Input
            aria-label={search.label}
            placeholder={search.placeholder}
            value={search.value}
            onChange={(e) => search.onChange(e.target.value)}
            className="w-full pl-9"
          />
        </div>
        <div className="flex flex-wrap items-center gap-2">
          {filters}
          {canClear && <Button variant="ghost" size="sm" onClick={onClear}>Clear</Button>}
        </div>
      </div>
    </div>
  );
}
