"use client";
import { useMemo, useState } from "react";
import Link from "next/link";
import { collection } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { useRequireAdmin } from "@/lib/auth/session";
import { donorFromDoc } from "@/lib/data/donors";
import { donationFromDoc, donationNumbers } from "@/lib/data/donations";
import { appealFromDoc, appealNumbers } from "@/lib/data/appeals";
import { pendingLabResults, searchPending, type PendingGroup } from "@/lib/data/lab-results";
import { applyLabBloodTypes } from "@/lib/data/donor-actions";
import { BLOOD_TYPES } from "@/lib/utils/blood-type-colors";
import { formatDateTime } from "@/lib/utils/format";
import { friendlyError } from "@/lib/utils/errors";
import { cn } from "@/lib/utils/cn";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { PageBody, PageHeader, table } from "@/components/ui/page-header";

export default function LabResultsPage() {
  const me = useRequireAdmin();
  const usersQuery = useMemo(() => collection(firestore, "users"), []);
  const recordsQuery = useMemo(() => collection(firestore, "donationRecords"), []);
  const appealsQuery = useMemo(() => collection(firestore, "emergencyAppeals"), []);
  const users = useFirestoreQuery(usersQuery, (d) => donorFromDoc(d.id, d.data()));
  const rawRecords = useFirestoreQuery(recordsQuery, (d) => ({ id: d.id, data: d.data() }));
  const appeals = useFirestoreQuery(appealsQuery, (d) => appealFromDoc(d.id, d.data()));

  const records = useMemo(() => {
    const names = new Map(users.data.map((u) => [u.id, { fullName: u.fullName, bloodNo: u.bloodNo }]));
    return rawRecords.data.map((r) => donationFromDoc(r.id, r.data, names));
  }, [rawRecords.data, users.data]);
  const numbers = useMemo(() => donationNumbers(records), [records]);
  const appealLabels = useMemo(() => {
    const nos = appealNumbers(appeals.data);
    return new Map(appeals.data.map((a) => [a.id, `${nos.get(a.id)} · ${a.bloodType} appeal · ${a.hospital}`]));
  }, [appeals.data]);
  const groups = useMemo(() => pendingLabResults(users.data, records, appealLabels), [users.data, records, appealLabels]);
  const waiting = groups.reduce((n, g) => n + g.rows.length, 0);
  const [search, setSearch] = useState("");
  const shown = useMemo(() => searchPending(groups, search, numbers), [groups, search, numbers]);
  const found = shown.reduce((n, g) => n + g.rows.length, 0);

  const loading = users.loading || rawRecords.loading || appeals.loading;
  const error = users.error ?? rawRecords.error ?? appeals.error;

  return (
    <PageBody>
      <PageHeader
        title="Lab Results Pending"
        description="Donors who have given blood but whose blood type is still the one they entered. Enter the lab results by group; check each row against the lab report by bag, DON and blood number, not by name."
      />
      {loading && <p className="text-sm text-muted-foreground">Loading…</p>}
      {error && <p className="text-sm text-destructive">Could not load: {friendlyError(error)}</p>}
      {!loading && !error && waiting === 0 && (
        <div className="rounded-xl border bg-card p-8 text-center text-sm text-muted-foreground">
          Every donor who has given blood has a lab-confirmed blood type. Corrections are made on the donor&apos;s page.
        </div>
      )}
      {!loading && !error && waiting > 0 && (
        <div className="flex flex-wrap items-center justify-between gap-3">
          <p className="text-sm text-muted-foreground">
            {search.trim() ? `${found} of ${waiting} waiting donors match. Only the rows shown are confirmed.` : `${waiting} donor${waiting === 1 ? "" : "s"} waiting in ${groups.length} group${groups.length === 1 ? "" : "s"}.`}
          </p>
          <Input type="search" aria-label="Search waiting donors" placeholder="Scan or type a bag, DON or blood number" className="w-full sm:w-80" value={search} onChange={(e) => setSearch(e.target.value)} />
        </div>
      )}
      {shown.map((g) => <GroupTable key={g.key} group={g} numbers={numbers} adminId={me.id} />)}
    </PageBody>
  );
}

function GroupTable({ group, numbers, adminId }: { group: PendingGroup; numbers: Map<string, string>; adminId: string }) {
  // Each row starts at the type the donor entered; staff change only those the lab found different.
  const [results, setResults] = useState<Record<string, string>>({});
  const [checking, setChecking] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [done, setDone] = useState<string | null>(null);
  const resultOf = (donorId: string, entered: string) => results[donorId] ?? entered;
  const rows = group.rows.map((r) => ({ ...r, lab: resultOf(r.donor.id, r.donor.bloodType) }));
  const differing = rows.filter((r) => r.lab !== r.donor.bloodType);
  const blank = rows.filter((r) => !r.lab);

  async function confirmAll() {
    setBusy(true);
    setError(null);
    try {
      const n = await applyLabBloodTypes(
        rows.map((r) => ({ donor: r.donor, bloodType: r.lab, kind: "confirm" as const })),
        { adminId, reason: `Lab results for ${group.label}` },
      );
      setDone(`${n} blood type${n === 1 ? "" : "s"} confirmed${differing.length ? `, ${differing.length} corrected` : ""}. The donors have been told.`);
      setChecking(false);
    } catch (err) {
      setError(friendlyError(err, "Could not save the lab results."));
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="space-y-2">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h2 className="text-base font-semibold">{group.label} <span className="font-normal text-muted-foreground">· {rows.length} waiting</span></h2>
        <Button onClick={() => setChecking(true)} disabled={busy || blank.length > 0 || rows.length === 0}>
          Confirm these {rows.length}
        </Button>
      </div>
      {done && <p className="rounded-md border bg-secondary px-4 py-2.5 text-sm" role="status">{done}</p>}
      {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
      <div className={table.wrap}>
        <table className={cn(table.table, "min-w-[1020px]")}>
          <thead>
            <tr className={table.headRow}>
              <th className={table.th}>Bag No.</th>
              <th className={table.th}>Record No.</th>
              <th className={table.th}>Blood No.</th>
              <th className={table.th}>Donor</th>
              <th className={table.th}>IC (last 4)</th>
              <th className={table.th}>Donated</th>
              <th className={table.th}>Entered by donor</th>
              <th className={table.th}>Lab result</th>
            </tr>
          </thead>
          <tbody>
            {rows.map((r) => (
              <tr key={r.donor.id} className={cn(table.row, r.lab !== r.donor.bloodType && "bg-wait/10")}>
                <td className={`${table.td} font-medium tabular-nums`}>
                  {r.record.bagNo || <span className="font-normal text-muted-foreground">None</span>}
                  {r.otherBags.map((d) => (
                    <div key={d.id} className="whitespace-nowrap text-xs font-normal text-muted-foreground">Earlier: {d.bagNo} ({numbers.get(d.id)})</div>
                  ))}
                </td>
                <td className={`${table.td} tabular-nums`}>{numbers.get(r.record.id) ?? "—"}</td>
                <td className={`${table.td} tabular-nums`}>{r.donor.bloodNo}</td>
                <td className={table.td}><Link href={`/donors/view?id=${r.donor.id}`} className="font-medium hover:underline">{r.donor.fullName}</Link></td>
                <td className={`${table.td} tabular-nums`}>{r.donor.icPassport ? r.donor.icPassport.slice(-4) : "—"}</td>
                <td className={`${table.td} whitespace-nowrap text-muted-foreground`}>{formatDateTime(r.record.donationDate)}</td>
                <td className={table.td}>{r.donor.bloodType || "—"}</td>
                <td className={table.td}>
                  <select
                    aria-label={`Lab result for ${r.donor.fullName} (${r.donor.bloodNo})`}
                    value={r.lab}
                    onChange={(e) => setResults((s) => ({ ...s, [r.donor.id]: e.target.value }))}
                    className={cn("h-8 rounded-md border border-input bg-card px-2 text-sm", r.lab !== r.donor.bloodType && "border-wait font-semibold")}
                  >
                    <option value="">Choose…</option>
                    {BLOOD_TYPES.map((t) => <option key={t} value={t}>{t}</option>)}
                  </select>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      {checking && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4" role="dialog" aria-modal="true" aria-label="Check before confirming">
          <div className="w-full max-w-lg rounded-xl border bg-card p-6 shadow-lg">
            <h2 className="text-lg font-semibold">Confirm {rows.length} lab blood type{rows.length === 1 ? "" : "s"}?</h2>
            <p className="mt-2 text-sm text-muted-foreground">
              {differing.length === 0
                ? "Every result matches what the donor entered. Each donor is told their blood type is confirmed."
                : `${differing.length} of them differ from what the donor entered and will be corrected; those donors are told the lab result. Check these once more against the lab report:`}
            </p>
            {differing.length > 0 && (
              <ul className="mt-3 max-h-60 space-y-1 overflow-y-auto rounded-md border bg-background p-3 text-sm">
                {differing.map((r) => (
                  <li key={r.donor.id} className="tabular-nums">
                    {r.donor.fullName} · IC {r.donor.icPassport.slice(-4)}{r.record.bagNo && ` · Bag ${r.record.bagNo}`} · {numbers.get(r.record.id)}: <span className="font-semibold">{r.donor.bloodType} → {r.lab}</span>
                  </li>
                ))}
              </ul>
            )}
            <div className="mt-6 flex justify-end gap-2">
              <Button variant="outline" onClick={() => setChecking(false)} disabled={busy}>Go back</Button>
              <Button onClick={confirmAll} disabled={busy}>{busy ? "Saving…" : `Confirm ${rows.length}`}</Button>
            </div>
          </div>
        </div>
      )}
    </section>
  );
}
