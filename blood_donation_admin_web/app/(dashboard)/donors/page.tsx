"use client";
import { Suspense, useMemo } from "react";
import Link from "next/link";
import { collection } from "firebase/firestore";
import { CheckCircle2 } from "lucide-react";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { calculateAge, donorFromDoc } from "@/lib/data/donors";
import { limitFromDoc } from "@/lib/data/donor-limits";
import { deferralFromDoc } from "@/lib/data/deferrals";
import { donorEligibility, type EligibilityStatus } from "@/lib/data/eligibility";
import { toIso } from "@/lib/data/convert";
import { compact } from "@/lib/utils/donor-identity";
import { formatDate } from "@/lib/utils/format";
import { cn } from "@/lib/utils/cn";
import { PageBody, PageHeader, SortableTh, StatusBadge, table } from "@/components/ui/page-header";
import { sortRows, useSort } from "@/lib/hooks/use-sort";
import { useUrlFilters } from "@/lib/hooks/use-url-filters";
import { MultiSelect } from "@/components/ui/multi-select";
import { BLOOD_TYPES } from "@/lib/utils/blood-type-colors";
import { MALAYSIAN_STATES } from "@/lib/utils/malaysian-states";
import { ListToolbar } from "@/components/ui/list-toolbar";
import { friendlyError } from "@/lib/utils/errors";

type SortKey = "name" | "bloodNo" | "bloodType" | "eligibility" | "last" | "count" | "age" | "mobile" | "location";
const placeOf = (d: { city: string; state: string }) => [d.city, d.state].filter(Boolean).join(", ");

/** Filters kept in the address bar, so they survive opening a donor and coming back. */
const DEFAULTS = { q: "", blood: [] as string[], state: [] as string[], can: "", source: "" };
const BLOOD_OPTIONS = BLOOD_TYPES.map((t) => ({ value: t, label: t }));
const STATE_OPTIONS = MALAYSIAN_STATES.map((s) => ({ value: s, label: s }));
const SELECT = "h-9 rounded-lg border border-input bg-card px-3 text-sm shadow-[0_1px_2px_rgba(17,17,19,0.04)]";

const TONE: Record<EligibilityStatus, "ok" | "wait" | "crimson" | "muted"> = {
  can: "ok", recovering: "wait", deferred: "crimson", not_eligible: "muted", deactivated: "muted",
};
/** Can donate first, then the soonest back, so sorting finds people to call. */
const RANK: Record<EligibilityStatus, number> = { can: 0, recovering: 1, deferred: 2, not_eligible: 3, deactivated: 4 };

export default function DonorsPage() {
  return (
    <Suspense fallback={<div className="p-8 text-muted-foreground">Loading…</div>}>
      <DonorList />
    </Suspense>
  );
}

function DonorList() {
  const { filters, update, reset } = useUrlFilters(DEFAULTS);
  const keyword = filters.q;
  const canOnly = filters.can === "1";
  const hasActiveFilter = keyword.trim() !== "" || filters.blood.length > 0 || filters.state.length > 0 || canOnly || filters.source !== "";
  const { sort, toggle } = useSort<SortKey>();

  const usersQuery = useMemo(() => collection(firestore, "users"), []);
  const recordsQuery = useMemo(() => collection(firestore, "donationRecords"), []);
  const deferralsQuery = useMemo(() => collection(firestore, "deferrals"), []);
  const { data: allDonors, loading, error } = useFirestoreQuery(usersQuery, (d) => donorFromDoc(d.id, d.data()));
  const records = useFirestoreQuery(recordsQuery, (d) => {
    const data = d.data();
    return {
      userId: (data.userId as string) ?? "",
      status: data.status === "cancelled" ? "cancelled" as const : "active" as const,
      donationDate: toIso(data.donationDate) ?? "",
      donationType: data.donationType === "component" ? "component" as const : "whole_blood" as const,
      nextEligibleDate: toIso(data.nextEligibleDate),
    };
  });
  const deferrals = useFirestoreQuery(deferralsQuery, (d) => deferralFromDoc(d.id, d.data()));
  const limitsQuery = useMemo(() => collection(firestore, "donorLimits"), []);
  const limits = useFirestoreQuery(limitsQuery, (d) => ({ id: d.id, limit: limitFromDoc(d.data()) }));

  // Each donor's history, eligibility, last donation and number of donations.
  const facts = useMemo(() => {
    const byUser = <T extends { userId: string }>(rows: T[]) => {
      const m = new Map<string, T[]>();
      for (const r of rows) m.set(r.userId, [...(m.get(r.userId) ?? []), r]);
      return m;
    };
    const recs = byUser(records.data.filter((r) => r.donationDate));
    const defs = byUser(deferrals.data);
    const held = new Map(limits.data.map((l) => [l.id, l.limit]));
    const now = new Date();
    return new Map(allDonors.map((d) => {
      const history = recs.get(d.id) ?? [];
      const counted = history.filter((r) => r.status !== "cancelled").sort((a, b) => b.donationDate.localeCompare(a.donationDate));
      const eligibility = donorEligibility({
        bloodType: d.bloodType, dateOfBirth: d.dateOfBirth, weightKg: d.weightKg, records: history, deferrals: defs.get(d.id) ?? [], now,
        deactivated: d.accountStatus === "deactivated", limit: d.identityId ? held.get(d.identityId) : null,
      });
      return [d.id, { eligibility, last: counted[0]?.donationDate ?? null, count: counted.length }];
    }));
  }, [allDonors, records.data, deferrals.data, limits.data]);

  const donors = useMemo(() => {
    const q = keyword.trim().toLowerCase();
    const sorted = sortRows([...allDonors].sort((a, b) => a.fullName.localeCompare(b.fullName)), sort, {
      name: (d) => d.fullName,
      bloodNo: (d) => d.bloodNo,
      bloodType: (d) => d.bloodType,
      eligibility: (d) => RANK[facts.get(d.id)!.eligibility.status],
      last: (d) => facts.get(d.id)?.last,
      count: (d) => facts.get(d.id)?.count,
      age: (d) => calculateAge(d.dateOfBirth),
      mobile: (d) => d.mobile,
      location: placeOf,
    });
    const picked = sorted.filter((d) =>
      (filters.blood.length === 0 || filters.blood.includes(d.bloodType)) &&
      (filters.state.length === 0 || filters.state.includes(d.state)) &&
      (!canOnly || facts.get(d.id)?.eligibility.status === "can") &&
      (filters.source === "" || (filters.source === "lab") === d.bloodTypeConfirmed));
    if (!q) return picked;
    // Numbers are typed as read off a card - "900101-14-5678", "bd1a2b3c" -
    // so they are compared without dashes, spaces or case.
    const numberQuery = compact(q);
    const hasNumber = (field: string) => numberQuery !== "" && compact(field).includes(numberQuery);
    return picked.filter((d) =>
      d.fullName.toLowerCase().includes(q) ||
      hasNumber(d.bloodNo) ||
      hasNumber(d.icPassport) ||
      hasNumber(d.mobile),
    );
  }, [allDonors, keyword, filters.blood, filters.state, filters.source, canOnly, sort, facts]);

  const busy = loading || records.loading || deferrals.loading;
  const loadError = error ?? records.error ?? deferrals.error;

  return (
    <PageBody>
      <PageHeader title="Donors" description="Registered donors. IC numbers stay hidden until you choose to show them." />

      <ListToolbar
        extra={
          <button
            type="button"
            aria-pressed={canOnly}
            onClick={() => update({ can: canOnly ? "" : "1" })}
            title="Donors who meet the age and weight rules, are not deferred and are past their recovery period"
            className={cn(
              "inline-flex h-9 items-center gap-2 rounded-lg border px-3 text-sm font-medium shadow-[0_1px_2px_rgba(17,17,19,0.04)] transition-colors",
              canOnly ? "border-ok bg-ok/10 text-ok" : "border-input bg-card hover:bg-secondary",
            )}
          >
            <CheckCircle2 className="h-4 w-4" aria-hidden />
            Can donate now
          </button>
        }
        count={donors.length === 1 ? "1 donor" : `${donors.length} donors`}
        search={{ label: "Search donors", placeholder: "Search by name, blood number, IC/passport, or mobile", value: keyword, onChange: (q) => update({ q }) }}
        filters={<>
          <MultiSelect label="Blood type" allLabel="All blood types" noun="blood types" options={BLOOD_OPTIONS} value={filters.blood} onChange={(blood) => update({ blood })} />
          <select aria-label="Blood type source" className={SELECT} value={filters.source} onChange={(e) => update({ source: e.target.value })}>
            <option value="">Any blood type source</option>
            <option value="self">Self-reported</option>
            <option value="lab">Lab confirmed</option>
          </select>
          <MultiSelect label="State" allLabel="All states" noun="states" options={STATE_OPTIONS} value={filters.state} onChange={(state) => update({ state })} />
        </>}
        canClear={hasActiveFilter}
        onClear={() => reset({})}
      />

      <div className={table.wrap}>
        <table className={cn(table.table, "min-w-[1080px]")}>
          <thead>
            <tr className={table.headRow}>
              <SortableTh label="Name" sortKey="name" sort={sort} onSort={toggle} />
              <SortableTh label="Blood No." sortKey="bloodNo" sort={sort} onSort={toggle} />
              <SortableTh label="Type" sortKey="bloodType" sort={sort} onSort={toggle} />
              <SortableTh label="Eligibility" sortKey="eligibility" sort={sort} onSort={toggle} />
              <SortableTh label="Last donation" sortKey="last" sort={sort} onSort={toggle} />
              <SortableTh label="Donations" sortKey="count" sort={sort} onSort={toggle} className="text-right" />
              <SortableTh label="Age" sortKey="age" sort={sort} onSort={toggle} className="text-right" />
              <SortableTh label="Mobile" sortKey="mobile" sort={sort} onSort={toggle} />
              <SortableTh label="Location" sortKey="location" sort={sort} onSort={toggle} />
            </tr>
          </thead>
          <tbody>
            {(busy || loadError || donors.length === 0) && (
              <tr>
                <td colSpan={9} className={cn(table.empty, loadError && "text-destructive")}>
                  {busy ? "Loading…" : loadError ? `Could not load donors: ${friendlyError(loadError)}` : hasActiveFilter ? "No donors match these filters." : "No donors found"}
                </td>
              </tr>
            )}
            {!busy && !loadError && donors.map((d) => {
              const f = facts.get(d.id)!;
              return (
                <tr key={d.id} className={cn(table.linkRow, d.accountStatus === "deactivated" && "text-muted-foreground")}>
                  <td className={table.td}>
                    <Link href={`/donors/view?id=${d.id}`} className={table.rowLink}>{d.fullName}</Link>
                  </td>
                  <td className={`${table.td} text-muted-foreground`}>{d.bloodNo}</td>
                  <td className={`${table.td} whitespace-nowrap`}>
                    <span className="rounded-full bg-crimson-soft px-2 py-0.5 text-xs font-semibold text-crimson">{d.bloodType || "?"}</span>
                    <span className="ml-1.5 text-xs text-muted-foreground">{d.bloodTypeConfirmed ? "Lab ✓" : "Self"}</span>
                  </td>
                  <td className={table.td} title={f.eligibility.detail ?? undefined}>
                    <StatusBadge tone={TONE[f.eligibility.status]}>{f.eligibility.label}</StatusBadge>
                  </td>
                  <td className={`${table.td} whitespace-nowrap`}>{f.last ? formatDate(f.last) : "—"}</td>
                  <td className={`${table.td} text-right tabular-nums`}>{f.count}</td>
                  <td className={`${table.td} text-right tabular-nums`}>{calculateAge(d.dateOfBirth) ?? "—"}</td>
                  <td className={`${table.td} whitespace-nowrap`}>{d.mobile || "—"}</td>
                  <td className={table.td}>{placeOf(d) || "—"}</td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
    </PageBody>
  );
}
