import * as React from "react";
import Link from "next/link";
import { ArrowDown, ArrowLeft, ArrowUp, ArrowUpDown } from "lucide-react";
import { cn } from "@/lib/utils/cn";

/**
 * Every console page opens the same way (DESIGN.md, web console): a 24 px
 * title with a one-line description on the left, the page's actions on the
 * right, and an optional back link above.
 */
export function PageHeader({
  title,
  description,
  actions,
  back,
  className,
}: {
  title: React.ReactNode;
  description?: React.ReactNode;
  actions?: React.ReactNode;
  back?: { href: string; label: string };
  className?: string;
}) {
  return (
    <div className={cn("space-y-3", className)}>
      {back && (
        <Link href={back.href} className="inline-flex items-center gap-1.5 text-sm text-muted-foreground hover:text-foreground">
          <ArrowLeft className="h-3.5 w-3.5" aria-hidden />
          {back.label}
        </Link>
      )}
      <div className="flex flex-wrap items-end justify-between gap-4">
        <div className="min-w-0 space-y-1">
          <h1 className="text-2xl font-semibold tracking-[-0.02em]">{title}</h1>
          {description && <p className="text-sm text-muted-foreground">{description}</p>}
        </div>
        {actions && <div className="flex flex-wrap items-center gap-2 print:hidden">{actions}</div>}
      </div>
    </div>
  );
}

/** The page body: full width with the console's standard padding. */
export function PageBody({ children, className }: { children: React.ReactNode; className?: string }) {
  return <div className={cn("space-y-6 p-4 sm:p-6 lg:p-8", className)}>{children}</div>;
}

/** Segmented filter (tabs above a table), as in most web consoles. */
export function SegmentedTabs<T extends string>({
  value,
  options,
  onChange,
  label,
}: {
  value: T;
  options: { value: T; label: string; count?: number }[];
  onChange: (v: T) => void;
  label: string;
}) {
  return (
    <div role="tablist" aria-label={label} className="inline-flex max-w-full overflow-x-auto rounded-lg border bg-card p-0.5 shadow-[0_1px_2px_rgba(17,17,19,0.04)]">
      {options.map((o) => (
        <button
          key={o.value}
          role="tab"
          aria-selected={value === o.value}
          onClick={() => onChange(o.value)}
          className={cn(
            "h-8 rounded-md px-3 text-sm font-medium whitespace-nowrap transition-colors",
            value === o.value ? "bg-secondary text-foreground" : "text-muted-foreground hover:text-foreground",
          )}
        >
          {o.label}
          {o.count !== undefined && <span className="ml-1.5 text-xs text-muted-foreground">{o.count}</span>}
        </button>
      ))}
    </div>
  );
}

/** Classes for the console's data tables, so every list reads the same. */
export const table = {
  wrap: "overflow-x-auto rounded-xl border bg-card shadow-[0_1px_2px_rgba(17,17,19,0.04)]",
  table: "w-full min-w-[640px] text-sm",
  headRow: "border-b bg-background text-left text-xs text-muted-foreground",
  th: "px-4 py-2.5 font-medium whitespace-nowrap",
  row: "border-b last:border-0 transition-colors hover:bg-background",
  /** A row that opens a detail page: put `rowLink` on the row's main link and the whole row becomes clickable. */
  linkRow: "group relative cursor-pointer border-b last:border-0 transition-colors hover:bg-background",
  /** Stretches the link over its row, so a click anywhere on the row follows it (Ctrl+click still opens a new tab). */
  rowLink: "font-medium underline-offset-4 group-hover:underline focus-visible:outline-none after:absolute after:inset-0 after:content-[''] focus-visible:after:ring-2 focus-visible:after:ring-inset focus-visible:after:ring-ring",
  td: "px-4 py-3 align-middle",
  empty: "px-4 py-10 text-center text-sm text-muted-foreground",
};

/**
 * A column header that sorts the table when clicked: ↕ while the column is
 * not sorted, ↑ or ↓ once it is.
 */
export function SortableTh<K extends string>({
  label,
  sortKey,
  sort,
  onSort,
  className,
}: {
  label: React.ReactNode;
  sortKey: K;
  sort: { key: K; dir: "asc" | "desc" } | null;
  onSort: (key: K) => void;
  className?: string;
}) {
  const active = sort?.key === sortKey;
  const Icon = !active ? ArrowUpDown : sort.dir === "asc" ? ArrowUp : ArrowDown;
  const right = className?.includes("text-right");
  return (
    <th className={cn(table.th, className)} aria-sort={active ? (sort.dir === "asc" ? "ascending" : "descending") : "none"}>
      <button
        type="button"
        onClick={() => onSort(sortKey)}
        className={cn(
          "-mx-1 inline-flex items-center gap-1 rounded px-1 hover:text-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring",
          right && "flex-row-reverse",
          active && "text-foreground",
        )}
      >
        {label}
        <Icon className={cn("h-3 w-3 shrink-0", !active && "opacity-50")} aria-hidden />
      </button>
    </th>
  );
}

/** Status badge: a neutral pill with a coloured dot and a word. */
export function StatusBadge({ tone, children }: { tone: "ok" | "wait" | "info" | "crimson" | "muted"; children: React.ReactNode }) {
  const dot = { ok: "bg-ok", wait: "bg-wait", info: "bg-info", crimson: "bg-crimson", muted: "bg-muted-foreground" }[tone];
  return (
    <span className="inline-flex items-center gap-1.5 whitespace-nowrap rounded-full border bg-card px-2 py-0.5 text-xs font-medium text-foreground/80">
      <span className={cn("h-1.5 w-1.5 rounded-full", dot)} aria-hidden />
      {children}
    </span>
  );
}
