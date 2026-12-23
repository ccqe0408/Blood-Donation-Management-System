"use client";
import { Suspense, useMemo, useState } from "react";
import { downloadCsv } from "@/lib/data/reports";
import { collection } from "firebase/firestore";
import { Download, Flag, SlidersHorizontal } from "lucide-react";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { useRequireAdmin } from "@/lib/auth/session";
import {
  DONATION_STATUS_LABELS, canEditDonation, donationFromDoc, donationNumbers, donationsToCsv, matchesSource,
} from "@/lib/data/donations";
import { isOverdue, openReportsQuery, reportFromDoc } from "@/lib/data/donation-reports";
import { APPEAL_TYPE_LABELS, appealFromDoc, appealNumbers, type AppealType } from "@/lib/data/appeals";
import { eventFromDoc, eventNumbers } from "@/lib/data/events";
import { DonationDetailDialog } from "@/components/donations/donation-detail-dialog";
import { SourceFilter, type SourceGroups } from "@/components/donations/source-filter";
import { BLOOD_TYPES } from "@/lib/utils/blood-type-colors";
import { PageBody, PageHeader, SortableTh, StatusBadge, table } from "@/components/ui/page-header";
import { sortRows, useSort } from "@/lib/hooks/use-sort";
import { useUrlFilters } from "@/lib/hooks/use-url-filters";
import { MultiSelect } from "@/components/ui/multi-select";
import { DateRangeFilter } from "@/components/ui/date-range-filter";
import { ListToolbar } from "@/components/ui/list-toolbar";
import { dateKey, rangeBounds, rangePreset } from "@/lib/dashboard/date-ranges";
import { Button } from "@/components/ui/button";
import { formatDate } from "@/lib/utils/format";
import { friendlyError } from "@/lib/utils/errors";
import { compact } from "@/lib/utils/donor-identity";
import { shortNumber } from "@/lib/utils/text";
import { cn } from "@/lib/utils/cn";

/**
 * Filters kept in the address bar (?range=month&src=e:abc…); the dashboard
 * links here with them. Only Recorded donations show until another status is chosen.
 */
const DEFAULTS = {
  q: "", range: "", from: "", to: "", src: [] as string[], blood: [] as string[], status: "active", by: [] as string[], record: "", report: "",
};
const BLOOD_OPTIONS = BLOOD_TYPES.map((t) => ({ value: t, label: t }));
const SELECT = "h-9 rounded-lg border border-input bg-card px-3 text-sm shadow-[0_1px_2px_rgba(17,17,19,0.04)]";
const SHORT_DAY = new Intl.DateTimeFormat("en-MY", { day: "numeric", month: "short" });

type SortKey = "number" | "date" | "donor" | "bloodNo" | "bloodType" | "volume" | "source" | "status";

export default function DonationRecordsPage() {
  return (
    <Suspense fallback={<div className="p-8 text-muted-foreground">Loading…</div>}>
      <DonationRecords />
    </Suspense>
  );
}

function DonationRecords() {
  const me = useRequireAdmin();
  const isSuperAdmin = me.role === "super_admin";

  const recordsQuery = useMemo(() => collection(firestore, "donationRecords"), []);
  const usersQuery = useMemo(() => collection(firestore, "users"), []);
  const adminsQuery = useMemo(() => collection(firestore, "admins"), []);
  const appealsQuery = useMemo(() => collection(firestore, "emergencyAppeals"), []);
  const eventsQuery = useMemo(() => collection(firestore, "events"), []);
  const rawRecords = useFirestoreQuery(recordsQuery, (d) => ({ id: d.id, data: d.data() }));
  const donors = useFirestoreQuery(
    usersQuery,
    (d) => [d.id, { fullName: d.data().fullName ?? "", bloodNo: d.data().bloodNo ?? "" }] as const,
  );
  const admins = useFirestoreQuery(adminsQuery, (d) => [d.id, (d.data().fullName as string | undefined) || d.id] as const);
  const appealRows = useFirestoreQuery(appealsQuery, (d) => appealFromDoc(d.id, d.data()));
  const eventRows = useFirestoreQuery(eventsQuery, (d) => eventFromDoc(d.id, d.data()));

  const reportsQuery = useMemo(() => openReportsQuery(), []);
  const reportRows = useFirestoreQuery(reportsQuery, (d) => reportFromDoc(d.id, d.data()));
  const reports = useMemo(() => new Map(reportRows.data.map((r) => [r.id, r])), [reportRows.data]);

  const appealNos = useMemo(() => appealNumbers(appealRows.data), [appealRows.data]);
  const eventNos = useMemo(() => eventNumbers(eventRows.data), [eventRows.data]);
  const appealsById = useMemo(() => new Map(appealRows.data.map((a) => [a.id, {
    label: `${a.bloodType} ${APPEAL_TYPE_LABELS[a.appealType].toLowerCase()} appeal · ${a.hospital}`,
    appealType: a.appealType,
    bloodType: a.bloodType,
    compatibleBloodTypes: a.compatibleBloodTypes,
  }])), [appealRows.data]);
  const appealLabels = useMemo(() => new Map([...appealsById].map(([id, a]) => [id, a.label])), [appealsById]);
  const adminNames = useMemo(() => new Map(admins.data), [admins.data]);
  const allRecords = useMemo(() => {
    const donorsById = new Map(donors.data);
    return rawRecords.data.map((r) => donationFromDoc(r.id, r.data, donorsById));
  }, [rawRecords.data, donors.data]);
  const numbers = useMemo(() => donationNumbers(allRecords), [allRecords]);
  const loading = rawRecords.loading || donors.loading;
  const loadError = rawRecords.error ?? donors.error;

  const { filters, update, reset } = useUrlFilters(DEFAULTS);
  const { q: keyword, blood: bloodTypes, src: sources, by: recorders } = filters;
  const status = filters.status === "cancelled" || filters.status === "all" ? filters.status : "active";
  // Only records with an unanswered donor report, cancelled ones included.
  const reportedOnly = filters.report === "open";
  const range = { range: filters.range, from: filters.from, to: filters.to };
  const bounds = useMemo(
    () => rangeBounds({ range: filters.range, from: filters.from, to: filters.to }),
    [filters.range, filters.from, filters.to],
  );
  // The open record is in the address too (?record=…), so the dashboard can link straight to it.
  const selectedId = filters.record || null;
  const setSelectedId = (id: string | null) => update({ record: id ?? "" });
  const { sort, toggle } = useSort<SortKey>();
  const selected = allRecords.find((r) => r.id === selectedId) ?? null;

  // Fewer-used filters wait behind "More filters"; it starts open when one of them is on.
  const hiddenOn = (bloodTypes.length > 0 ? 1 : 0) + (status !== "active" ? 1 : 0) + (recorders.length > 0 ? 1 : 0);
  const [moreOpen, setMoreOpen] = useState(hiddenOn > 0);
  const hasActiveFilter = keyword.trim() !== "" || sources.length > 0 || rangePreset(range) !== "" || hiddenOn > 0 || reportedOnly;

  // Events and appeals that have donations, newest first, for the source filter.
  const sourceOptions = useMemo<SourceGroups>(() => {
    const eventIds = new Set(allRecords.filter((r) => !r.appealId && r.eventId).map((r) => r.eventId));
    const appealIds = new Set(allRecords.filter((r) => r.appealId).map((r) => r.appealId!));
    const events = eventRows.data
      .filter((e) => eventIds.has(e.id))
      .sort((a, b) => b.startTime.localeCompare(a.startTime))
      .map((e) => {
        const no = eventNos.get(e.id) ?? "";
        return { value: `e:${e.id}`, short: e.name, label: e.name, meta: `${SHORT_DAY.format(new Date(e.startTime))} · ${shortNumber(no)}`, search: `${e.name} ${e.locationName} ${no}` };
      });
    // Records of an event that is no longer in the list still get a choice.
    const known = new Set(eventRows.data.map((e) => e.id));
    for (const id of eventIds) {
      if (known.has(id)) continue;
      const name = allRecords.find((r) => r.eventId === id)?.eventName || "Event";
      events.push({ value: `e:${id}`, short: name, label: name, meta: "", search: name });
    }
    const appeals = appealRows.data
      .filter((a) => appealIds.has(a.id))
      .sort((a, b) => b.createdAt.localeCompare(a.createdAt))
      .map((a) => {
        const no = appealNos.get(a.id) ?? "";
        return { value: `a:${a.id}`, short: `${a.bloodType} · ${a.hospital}`, label: `${a.bloodType} · ${a.hospital}`, meta: `${SHORT_DAY.format(new Date(a.createdAt))} · ${shortNumber(no)}`, search: `${a.bloodType} ${a.hospital} ${no}` };
      });
    const groups = [
      { value: "events", label: "All events" },
      { value: "appeals", label: "All appeals" },
      ...(Object.keys(APPEAL_TYPE_LABELS) as AppealType[]).map((t) => ({ value: `type:${t}`, label: `${APPEAL_TYPE_LABELS[t]} appeals` })),
    ];
    return { groups, events, appeals };
  }, [allRecords, eventRows.data, appealRows.data, eventNos, appealNos]);

  // Admins who recorded something, with "Me" first: one tick shows the records you can change.
  const recorderOptions = useMemo(() => {
    const ids = new Set(allRecords.map((r) => r.recordedBy).filter(Boolean));
    ids.delete(me.id);
    const others = [...ids]
      .map((id) => ({ value: id, label: adminNames.get(id) ?? "Unknown admin" }))
      .sort((a, b) => a.label.localeCompare(b.label));
    return [{ value: me.id, label: `Me (${me.fullName || "you"})` }, ...others];
  }, [allRecords, adminNames, me.id, me.fullName]);

  const sourceLabel = (r: (typeof allRecords)[number]) => (r.appealId ? appealsById.get(r.appealId)?.label ?? r.eventName : r.eventName);

  const records = useMemo(() => {
    const q = keyword.trim().toLowerCase();
    const shown = allRecords.filter((r) => {
      if (reportedOnly) {
        if (!reports.has(r.id)) return false;
      } else if (status !== "all" && r.status !== status) return false;
      if (!matchesSource(r, sources, (id) => appealsById.get(id)?.appealType)) return false;
      if (bloodTypes.length > 0 && !bloodTypes.includes(r.bloodType)) return false;
      if (recorders.length > 0 && !recorders.includes(r.recordedBy)) return false;
      // Compare local calendar days: the stored time is UTC, and a donation at
      // 7 am in Malaysia is still the previous day in UTC.
      if (bounds && (dateKey(r.donationDate) < bounds.from || dateKey(r.donationDate) > bounds.to)) return false;
      if (q) {
        const texts = [
          r.donorName, r.bloodNo, numbers.get(r.id) ?? "",
          r.appealId ? appealNos.get(r.appealId) ?? "" : eventNos.get(r.eventId) ?? "",
        ];
        const bag = compact(q);
        if (!texts.some((t) => t.toLowerCase().includes(q)) && !(bag && r.bagNo && compact(r.bagNo).includes(bag))) return false;
      }
      return true;
    }).sort((a, b) => (reportedOnly
      ? (reports.get(a.id)?.dueAt ?? "").localeCompare(reports.get(b.id)?.dueAt ?? "")
      : b.donationDate.localeCompare(a.donationDate)));
    return sortRows(shown, sort, {
      number: (r) => numbers.get(r.id) ?? "",
      date: (r) => r.donationDate,
      donor: (r) => r.donorName,
      bloodNo: (r) => r.bloodNo,
      bloodType: (r) => r.bloodType,
      volume: (r) => r.volumeMl,
      source: (r) => (r.appealId ? appealsById.get(r.appealId)?.label ?? r.eventName : r.eventName),
      status: (r) => r.status,
    });
  }, [allRecords, keyword, bloodTypes, sources, recorders, status, bounds, sort, appealsById, numbers, appealNos, eventNos, reportedOnly, reports]);

  const clearFilters = () => reset({ record: filters.record });

  function handleExport() {
    const stamp = dateKey(new Date());
    downloadCsv(donationsToCsv(records, adminNames, appealLabels, numbers), `donation-records-${stamp}.csv`);
  }

  return (
    <PageBody>
      <PageHeader
        title="Donation Records"
        description="Every donation recorded at events and for appeals. Edits and cancellations keep a history."
        actions={<Button variant="outline" onClick={handleExport} disabled={records.length === 0}><Download />Export CSV</Button>}
      />

      <div className="space-y-2">
        {reportRows.error && <p className="text-sm text-destructive">Could not load donors&apos; reports: {friendlyError(reportRows.error)}</p>}
        <ListToolbar
          tabs={
            <button
              type="button"
              aria-pressed={reportedOnly}
              onClick={() => update({ report: reportedOnly ? "" : "open" })}
              title="Records a donor says are wrong and that still need an answer, earliest reply date first"
              className={cn(
                "inline-flex h-9 items-center gap-2 rounded-lg border px-3 text-sm font-medium shadow-[0_1px_2px_rgba(17,17,19,0.04)] transition-colors",
                reportedOnly ? "border-crimson bg-crimson-soft text-crimson" : "border-input bg-card hover:bg-secondary",
              )}
            >
              <Flag className="h-4 w-4" aria-hidden />
              Donor reports
              <span className={cn("rounded-md px-1.5 text-xs leading-5", reportedOnly ? "bg-card" : reports.size > 0 ? "bg-crimson-soft text-crimson" : "bg-secondary text-muted-foreground")}>{reports.size}</span>
            </button>
          }
          count={records.length === 1 ? "1 record" : `${records.length} records`}
          search={{
            label: "Search records",
            placeholder: "Donor name, blood number, or DON / EVT / APL number",
            value: keyword,
            onChange: (q) => update({ q }),
          }}
          filters={<>
            <DateRangeFilter label="Donation date" presets={["today", "last7", "week", "month", "lastmonth", "year"]} value={range} onChange={(r) => update(r)} />
            <SourceFilter options={sourceOptions} value={sources} onChange={(src) => update({ src })} />
            <Button
              variant="outline"
              aria-expanded={moreOpen}
              aria-controls="more-filters"
              onClick={() => setMoreOpen((o) => !o)}
              className={cn(hiddenOn > 0 && "border-foreground/30")}
            >
              <SlidersHorizontal />More filters{hiddenOn > 0 && <span className="rounded-md bg-secondary px-1.5 text-xs tabular-nums">{hiddenOn}</span>}
            </Button>
          </>}
          canClear={hasActiveFilter}
          onClear={clearFilters}
        />
        {moreOpen && (
          <div id="more-filters" className="flex flex-wrap items-center justify-end gap-2 rounded-lg border bg-card/60 px-3 py-2">
            <MultiSelect label="Blood type" allLabel="All blood types" noun="blood types" options={BLOOD_OPTIONS} value={bloodTypes} onChange={(blood) => update({ blood })} />
            <select aria-label="Status" className={SELECT} value={status} onChange={(e) => update({ status: e.target.value })}>
              <option value="active">Recorded</option>
              <option value="cancelled">Cancelled</option>
              <option value="all">All statuses</option>
            </select>
            <MultiSelect label="Recorded by" allLabel="Recorded by anyone" noun="admins" options={recorderOptions} value={recorders} onChange={(by) => update({ by })} align="right" />
          </div>
        )}
      </div>

      <div className={table.wrap}>
        <table className={table.table}>
          <thead>
            <tr className={table.headRow}>
              <SortableTh label="No." sortKey="number" sort={sort} onSort={toggle} />
              <SortableTh label="Date" sortKey="date" sort={sort} onSort={toggle} />
              <SortableTh label="Donor" sortKey="donor" sort={sort} onSort={toggle} />
              <SortableTh label="Blood No." sortKey="bloodNo" sort={sort} onSort={toggle} />
              <SortableTh label="Type" sortKey="bloodType" sort={sort} onSort={toggle} />
              <SortableTh label="Volume" sortKey="volume" sort={sort} onSort={toggle} />
              <SortableTh label="Event / Appeal" sortKey="source" sort={sort} onSort={toggle} />
              <SortableTh label="Status" sortKey="status" sort={sort} onSort={toggle} />
            </tr>
          </thead>
          <tbody>
            {(loading || loadError || records.length === 0) && (
              <tr>
                <td colSpan={8} className={`px-4 py-6 text-center ${loadError ? "text-destructive" : "text-muted-foreground"}`}>
                  {loading ? "Loading…" : loadError ? `Could not load records: ${friendlyError(loadError)}` : hasActiveFilter ? "No donation records match these filters." : "No donation records"}
                </td>
              </tr>
            )}
            {!loading && !loadError && records.map((r) => (
              <tr key={r.id} className="cursor-pointer border-b last:border-0 hover:bg-secondary/50" onClick={() => setSelectedId(r.id)}>
                <td className="px-4 py-3 whitespace-nowrap tabular-nums text-muted-foreground">{numbers.get(r.id)}</td>
                <td className="px-4 py-3 whitespace-nowrap">{formatDate(r.donationDate)}</td>
                <td className="px-4 py-3">{r.donorName}</td>
                <td className="px-4 py-3 text-muted-foreground">{r.bloodNo}</td>
                <td className="px-4 py-3">
                  <span className="rounded-full bg-crimson-soft px-2 py-0.5 text-xs font-semibold text-crimson">{r.bloodType}</span>
                </td>
                <td className="px-4 py-3">{r.volumeMl} ml</td>
                <td className="max-w-[300px] px-4 py-3">
                  <span className="block truncate" title={sourceLabel(r)}>{sourceLabel(r)}</span>
                  <span className="block text-xs tabular-nums text-muted-foreground">
                    {r.appealId ? appealNos.get(r.appealId) : eventNos.get(r.eventId)}
                  </span>
                </td>
                <td className={cn("px-4 py-3", r.status === "cancelled" && "text-muted-foreground")}>
                  {DONATION_STATUS_LABELS[r.status]}
                  {reports.has(r.id) && (
                    <span className="mt-1 block">
                      {isOverdue(reports.get(r.id)!) ? <StatusBadge tone="crimson">Donor report overdue</StatusBadge> : <StatusBadge tone="wait">Donor report</StatusBadge>}
                    </span>
                  )}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {selected && (
        <DonationDetailDialog
          key={selected.id}
          record={selected}
          number={numbers.get(selected.id)}
          recordedByName={adminNames.get(selected.recordedBy) ?? selected.recordedBy}
          adminNames={adminNames}
          adminId={me.id}
          canEdit={canEditDonation(selected, me.id, isSuperAdmin)}
          appeal={selected.appealId ? appealsById.get(selected.appealId) ?? null : null}
          onClose={() => setSelectedId(null)}
        />
      )}
    </PageBody>
  );
}
