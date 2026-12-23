"use client";
import { Suspense, useMemo } from "react";
import Link from "next/link";
import { collection } from "firebase/firestore";
import { AlertTriangle, Plus, X, UserRound } from "lucide-react";
import { DateRangeFilter } from "@/components/ui/date-range-filter";
import { ListToolbar } from "@/components/ui/list-toolbar";
import { dateKey, overlapsRange, rangeBounds, rangeLabel, rangePreset } from "@/lib/dashboard/date-ranges";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import {
  APPEAL_TYPE_LABELS, URGENCY_LABELS, appealFromDoc, appealNumbers, displayStatus, needsAttention,
  type AppealRecord, type AppealStatus, type AppealType, type AppealUrgency,
} from "@/lib/data/appeals";
import { BLOOD_TYPES } from "@/lib/utils/blood-type-colors";
import { Button } from "@/components/ui/button";
import { PageBody, PageHeader, SegmentedTabs, SortableTh, StatusBadge, table } from "@/components/ui/page-header";
import { sortRows, useSort } from "@/lib/hooks/use-sort";
import { useUrlFilters } from "@/lib/hooks/use-url-filters";
import { MultiSelect } from "@/components/ui/multi-select";
import { cn } from "@/lib/utils/cn";
import { formatDateTime } from "@/lib/utils/format";
import { friendlyError } from "@/lib/utils/errors";
import { useRequireAdmin } from "@/lib/auth/session";

type Tab = AppealStatus | "all";
const STATUSES: { value: AppealStatus; label: string; tone: "ok" | "info" | "muted" | "crimson" }[] = [
  { value: "active", label: "Active", tone: "crimson" },
  { value: "fulfilled", label: "Fulfilled", tone: "ok" },
  { value: "expired", label: "Expired", tone: "muted" },
  { value: "closed", label: "Closed", tone: "muted" },
];
const TABS: { value: Tab; label: string }[] = [...STATUSES, { value: "all", label: "All" }];

/** Most severe first when sorted high to low: Critical, then High, then Normal. */
const URGENCY_RANK: Record<AppealUrgency, number> = { critical: 3, high: 2, normal: 1 };
const STATUS_RANK: Record<AppealStatus, number> = { active: 1, fulfilled: 2, expired: 3, closed: 4 };

type SortKey = "number" | "bloodType" | "hospital" | "type" | "urgency" | "progress" | "pledged" | "until" | "status";

/** When an appeal stopped asking for donors: when it was closed, otherwise its deadline. */
const endedAt = (a: AppealRecord) => a.closedAt ?? a.expiredAt;
const progress = (a: AppealRecord) => (a.unitsNeeded > 0 ? a.unitsCollected / a.unitsNeeded : 0);

/** Filters kept in the address bar (?tab=all&blood=O-,A-&range=next7…), so they survive opening an appeal and coming back. */
const DEFAULTS = { tab: "active", q: "", blood: [] as string[], type: "", urgency: [] as string[], range: "", from: "", to: "", attention: "", cfrom: "", cto: "", mine: "" };
const BLOOD_OPTIONS = BLOOD_TYPES.map((t) => ({ value: t, label: t }));
const URGENCY_OPTIONS = (Object.keys(URGENCY_LABELS) as AppealUrgency[]).map((u) => ({ value: u, label: URGENCY_LABELS[u] }));

const SELECT = "h-9 rounded-lg border border-input bg-card px-3 text-sm shadow-[0_1px_2px_rgba(17,17,19,0.04)]";

export default function AppealsListPage() {
  return (
    <Suspense fallback={<div className="p-8 text-muted-foreground">Loading…</div>}>
      <AppealsList />
    </Suspense>
  );
}

function AppealsList() {
  const { filters, update, reset } = useUrlFilters(DEFAULTS);
  const tab: Tab = TABS.some((t) => t.value === filters.tab) ? (filters.tab as Tab) : "active";
  const setTab = (t: Tab) => update({ tab: t });
  const keyword = filters.q;
  const appealType = filters.type as AppealType | "";
  const range = { range: filters.range, from: filters.from, to: filters.to };
  const bounds = useMemo(
    () => rangeBounds({ range: filters.range, from: filters.from, to: filters.to }),
    [filters.range, filters.from, filters.to],
  );
  const attention = filters.attention === "1";
  // Set only by links from Reports: appeals created in the report's range.
  const created = useMemo(
    () => (filters.cfrom || filters.cto ? { from: filters.cfrom || "0000-01-01", to: filters.cto || "9999-12-31" } : null),
    [filters.cfrom, filters.cto],
  );
  const { sort, toggle } = useSort<SortKey>();
  const me = useRequireAdmin();
  const mine = filters.mine === "1";
  const hasActiveFilter = mine || keyword.trim() !== "" || filters.blood.length > 0 || appealType !== "" || filters.urgency.length > 0 || rangePreset(range) !== "" || attention || created !== null;

  const appealsQuery = useMemo(() => collection(firestore, "emergencyAppeals"), []);
  const { data: all, loading, error } = useFirestoreQuery(appealsQuery, (d) => appealFromDoc(d.id, d.data()));

  const numbers = useMemo(() => appealNumbers(all), [all]);

  // The filters apply to every status, so each tab count says how many match.
  const matching = useMemo(() => {
    const q = keyword.trim().toLowerCase();
    return all.filter((a) =>
      (!q || a.hospital.toLowerCase().includes(q) || a.hospitalAddress.toLowerCase().includes(q) || (numbers.get(a.id) ?? "").toLowerCase().includes(q)) &&
      (filters.blood.length === 0 || filters.blood.includes(a.bloodType)) &&
      (!appealType || a.appealType === appealType) &&
      (filters.urgency.length === 0 || filters.urgency.includes(a.urgency)) &&
      overlapsRange(a.expiredAt, a.expiredAt, bounds) &&
      (!created || (dateKey(a.createdAt) >= created.from && dateKey(a.createdAt) <= created.to)) &&
      (!attention || needsAttention(a)) &&
      (!mine || a.ownerId === me.id));
  }, [all, numbers, keyword, filters.blood, appealType, filters.urgency, bounds, attention, created, mine, me.id]);
  const attentionCount = useMemo(() => all.filter((a) => needsAttention(a)).length, [all]);

  const appeals = useMemo(() => {
    const shown = tab === "all" ? [...matching] : matching.filter((a) => displayStatus(a) === tab);
    // Default order: active appeals by how urgent they are, then the soonest
    // deadline; everything else by when it ended, the most recent first.
    shown.sort(tab === "active"
      ? (a, b) => URGENCY_RANK[b.urgency] - URGENCY_RANK[a.urgency] || a.expiredAt.localeCompare(b.expiredAt)
      : (a, b) => endedAt(b).localeCompare(endedAt(a)));
    return sortRows(shown, sort, {
      number: (a) => a.createdAt,
      bloodType: (a) => a.bloodType,
      hospital: (a) => a.hospital,
      type: (a) => APPEAL_TYPE_LABELS[a.appealType],
      urgency: (a) => URGENCY_RANK[a.urgency],
      progress,
      pledged: (a) => a.pledgeCount,
      until: (a) => a.expiredAt,
      status: (a) => STATUS_RANK[displayStatus(a)],
    });
  }, [matching, tab, sort]);

  const counts = useMemo(() => {
    const c: Record<Tab, number> = { active: 0, fulfilled: 0, expired: 0, closed: 0, all: matching.length };
    for (const a of matching) c[displayStatus(a)]++;
    return c;
  }, [matching]);

  const columns = tab === "all" ? 9 : 8;

  const clearFilters = () => reset({ tab });

  return (
    <PageBody>
      <PageHeader
        title="Appeals"
        description="Ask nearby donors of a compatible blood type to come and donate, for a patient in need or when stock runs low."
        actions={<Button asChild variant="crimson"><Link href="/emergency/create"><Plus />New appeal</Link></Button>}
      />

      <ListToolbar
        tabs={<SegmentedTabs label="Appeal status" value={tab} onChange={setTab} options={TABS.map((t) => ({ ...t, count: counts[t.value] }))} />}
        extra={<>
            <Button
            variant="outline"
            aria-pressed={mine}
            title="Only the ones you look after"
            className={cn(mine && "border-foreground bg-secondary")}
            onClick={() => update({ mine: mine ? "" : "1" })}
          >
            <UserRound />Mine
          </Button>
            <button
              type="button"
              aria-pressed={attention}
              onClick={() => update(attention ? { attention: "" } : { attention: "1", tab: "active" })}
              title="Active appeals due within 3 days with less than half of the units donated"
              className={cn(
                "inline-flex h-9 items-center gap-2 rounded-lg border px-3 text-sm font-medium shadow-[0_1px_2px_rgba(17,17,19,0.04)] transition-colors",
                attention ? "border-crimson bg-crimson-soft text-crimson" : "border-input bg-card hover:bg-secondary",
              )}
            >
              <AlertTriangle className="h-4 w-4" aria-hidden />
              Needs attention
              <span className={cn("rounded-md px-1.5 text-xs leading-5", attention ? "bg-card" : attentionCount > 0 ? "bg-crimson-soft text-crimson" : "bg-secondary text-muted-foreground")}>{attentionCount}</span>
            </button>
        </>}
        count={appeals.length === 1 ? "1 appeal" : `${appeals.length} appeals`}
        search={{ label: "Search appeals", placeholder: "Search number, blood bank or address", value: keyword, onChange: (q) => update({ q }) }}
        filters={<>
          <MultiSelect label="Blood type" allLabel="All blood types" noun="blood types" options={BLOOD_OPTIONS} value={filters.blood} onChange={(blood) => update({ blood })} />
          <select aria-label="Appeal type" className={SELECT} value={appealType} onChange={(e) => update({ type: e.target.value })}>
            <option value="">All types</option>
            {(Object.keys(APPEAL_TYPE_LABELS) as AppealType[]).map((k) => <option key={k} value={k}>{APPEAL_TYPE_LABELS[k]}</option>)}
          </select>
          <MultiSelect label="Urgency" allLabel="All urgencies" noun="urgencies" options={URGENCY_OPTIONS} value={filters.urgency} onChange={(urgency) => update({ urgency })} />
          <DateRangeFilter label="Deadline" presets={["today", "next3", "next7", "month"]} value={range} onChange={(r) => update(r)}
            anyLabel="Any deadline" labels={{ today: "Due today", next3: "Due in 3 days", next7: "Due in 7 days", month: "Due this month", custom: "Custom deadline range" }} />
          {created && (
            <button
              type="button"
              onClick={() => update({ cfrom: "", cto: "" })}
              aria-label="Remove the created date filter"
              className="inline-flex h-9 items-center gap-1.5 rounded-lg border border-foreground/20 bg-secondary px-3 text-sm font-medium"
            >
              Created {rangeLabel({ range: "custom", from: filters.cfrom, to: filters.cto })}
              <X className="h-3.5 w-3.5 opacity-60" aria-hidden />
            </button>
          )}
        </>}
        canClear={hasActiveFilter}
        onClear={clearFilters}
      />

      {error && <p className="text-sm text-destructive">Could not load appeals: {friendlyError(error)}</p>}
      <div className={table.wrap}>
        <table className={table.table}>
          <thead>
            <tr className={table.headRow}>
              <SortableTh label="No." sortKey="number" sort={sort} onSort={toggle} />
              <SortableTh label="Blood type" sortKey="bloodType" sort={sort} onSort={toggle} />
              <SortableTh label="Blood bank" sortKey="hospital" sort={sort} onSort={toggle} />
              <SortableTh label="Type" sortKey="type" sort={sort} onSort={toggle} />
              <SortableTh label="Urgency" sortKey="urgency" sort={sort} onSort={toggle} />
              {tab === "all" && <SortableTh label="Status" sortKey="status" sort={sort} onSort={toggle} />}
              <SortableTh label="Units donated" sortKey="progress" sort={sort} onSort={toggle} className="w-[28%]" />
              <SortableTh label="Pledged" sortKey="pledged" sort={sort} onSort={toggle} className="text-right" />
              <SortableTh label="Until" sortKey="until" sort={sort} onSort={toggle} />
            </tr>
          </thead>
          <tbody>
            {loading && <tr><td colSpan={columns} className={table.empty}>Loading…</td></tr>}
            {!loading && !error && appeals.length === 0 && <tr><td colSpan={columns} className={table.empty}>{attention && !keyword && filters.blood.length === 0 && filters.urgency.length === 0 && !appealType && !bounds ? "No appeal needs attention: none is due within 3 days with less than half donated." : hasActiveFilter ? "No appeals match these filters." : "No appeals here."}</td></tr>}
            {appeals.map((a) => {
              const pct = a.unitsNeeded > 0 ? Math.min(100, Math.round((a.unitsCollected / a.unitsNeeded) * 100)) : 0;
              return (
                <tr key={a.id} className={table.linkRow}>
                  <td className={`${table.td} whitespace-nowrap`}>
                    <div className="font-medium tabular-nums">{numbers.get(a.id)}</div>
                    <div className="text-xs text-muted-foreground">{formatDateTime(a.createdAt)}</div>
                  </td>
                  <td className={table.td}>
                    <span className="inline-grid h-7 min-w-[42px] place-items-center rounded-full bg-crimson-soft px-2 text-sm font-semibold text-crimson">{a.bloodType}</span>
                  </td>
                  <td className={table.td}>
                    <Link href={`/emergency/view?id=${a.id}`} className={table.rowLink}>{a.hospital}</Link>
                  </td>
                  <td className={`${table.td} whitespace-nowrap`}>{APPEAL_TYPE_LABELS[a.appealType]}</td>
                  <td className={table.td}>
                    <StatusBadge tone={a.urgency === "normal" ? "muted" : "crimson"}>{URGENCY_LABELS[a.urgency]}</StatusBadge>
                  </td>
                  {tab === "all" && (() => {
                    const st = STATUSES.find((x) => x.value === displayStatus(a))!;
                    return <td className={table.td}><StatusBadge tone={st.tone}>{st.label}</StatusBadge></td>;
                  })()}
                  <td className={table.td}>
                    <div className="flex items-center gap-3">
                      <div className="h-1.5 flex-1 overflow-hidden rounded-full bg-secondary">
                        <div className="h-full rounded-full bg-crimson" style={{ width: `${pct}%` }} />
                      </div>
                      <span className="w-16 shrink-0 text-right text-muted-foreground">{a.unitsCollected} / {a.unitsNeeded}</span>
                    </div>
                  </td>
                  <td className={`${table.td} text-right`}>{a.pledgeCount}</td>
                  <td className={`${table.td} whitespace-nowrap text-muted-foreground`}>{formatDateTime(a.expiredAt)}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </PageBody>
  );
}
