"use client";
import { Suspense, useMemo, useState } from "react";
import Link from "next/link";
import { collection, limit, orderBy, query } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { useRequireAdmin } from "@/lib/auth/session";
import { useUrlFilters } from "@/lib/hooks/use-url-filters";
import { AUDIT_ACTION_GROUPS, AUDIT_ACTION_LABELS, auditEntryFromDoc, type AuditAction } from "@/lib/data/audit-log";
import { adminFromDoc } from "@/lib/data/admins";
import { changeLines, filterActivity, targetHref } from "@/lib/data/activity";
import { canRestore, laterChanges, restoreEntry } from "@/lib/data/restore";
import { RestoreDialog } from "@/components/activity/restore-dialog";
import { SENDING_ACTIONS, WithdrawFromLog } from "@/components/notices/withdraw-from-log";
import { Button } from "@/components/ui/button";
import type { AuditEntry } from "@/lib/data/audit-log";
import { rangeBounds } from "@/lib/dashboard/date-ranges";
import { formatDateTime } from "@/lib/utils/format";
import { friendlyError } from "@/lib/utils/errors";
import { cn } from "@/lib/utils/cn";
import { DateRangeFilter } from "@/components/ui/date-range-filter";
import { ListToolbar } from "@/components/ui/list-toolbar";
import { PageBody, PageHeader, table } from "@/components/ui/page-header";

const DEFAULTS = { q: "", actor: "", action: "", target: "", range: "", from: "", to: "" };
const SELECT = "h-9 rounded-lg border border-input bg-card px-3 text-sm shadow-[0_1px_2px_rgba(17,17,19,0.04)]";
/** The newest entries are loaded; older ones stay in the database. */
const LOADED = 2000;

export default function ActivityPage() {
  return (
    <Suspense fallback={<div className="p-8 text-muted-foreground">Loading…</div>}>
      <ActivityLog />
    </Suspense>
  );
}

/**
 * Every change staff made, newest first: who, when, what, before → after and
 * why. Entries can only be added, never edited or deleted, so the log can be
 * trusted. Super admins see everyone's; other admins see their own.
 */
function ActivityLog() {
  const me = useRequireAdmin();
  const { filters, update, reset } = useUrlFilters(DEFAULTS);
  const logQuery = useMemo(() => query(collection(firestore, "auditLog"), orderBy("at", "desc"), limit(LOADED)), []);
  const adminsQuery = useMemo(() => collection(firestore, "admins"), []);
  const log = useFirestoreQuery(logQuery, (d) => auditEntryFromDoc(d.id, d.data()));
  const admins = useFirestoreQuery(adminsQuery, (d) => adminFromDoc(d.id, d.data()));
  const names = useMemo(() => new Map(admins.data.map((a) => [a.id, a.fullName || a.email])), [admins.data]);

  const isSuper = me.role === "super_admin";
  const [restoring, setRestoring] = useState<AuditEntry | null>(null);
  const [withdrawing, setWithdrawing] = useState<AuditEntry | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const actor = isSuper ? filters.actor : me.id;
  const range = { range: filters.range, from: filters.from, to: filters.to };
  const rows = useMemo(() => {
    const q = filters.q.trim().toLowerCase();
    return filterActivity(log.data, { actor, action: filters.action, target: filters.target, bounds: rangeBounds(range) })
      .filter((e) => !q || [e.targetLabel, e.reason ?? "", names.get(e.actorId) ?? ""].some((t) => t.toLowerCase().includes(q)));
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [log.data, actor, filters.q, filters.action, filters.target, filters.range, filters.from, filters.to, names]);
  const targetLabel = filters.target ? log.data.find((e) => e.targetId === filters.target)?.targetLabel : null;
  const filtered = Object.entries(filters).some(([k, v]) => v !== DEFAULTS[k as keyof typeof DEFAULTS]);

  return (
    <PageBody>
      <PageHeader
        title={isSuper ? "Activity Log" : "My Activity"}
        description={isSuper
          ? "Every change staff made in the console: who, when, what changed and why. Entries cannot be edited or deleted."
          : "Every change you made in the console. Entries cannot be edited or deleted."}
        actions={
          <DateRangeFilter
            label="When"
            presets={["today", "last7", "month", "lastmonth", "year"]}
            value={range}
            onChange={(r) => update(r)}
          />
        }
      />

      {notice && <p className="rounded-md border bg-secondary px-4 py-2.5 text-sm" role="status">{notice}</p>}
      <ListToolbar
        count={rows.length === 1 ? "1 entry" : `${rows.length} entries`}
        search={{ label: "Search the activity log", placeholder: "Search by what it was about, reason or name", value: filters.q, onChange: (q) => update({ q }) }}
        filters={<>
          {isSuper && <select aria-label="Who" className={SELECT} value={filters.actor} onChange={(e) => update({ actor: e.target.value })}>
            <option value="">Everyone</option>
            {admins.data.slice().sort((a, b) => a.fullName.localeCompare(b.fullName)).map((a) => (
              <option key={a.id} value={a.id}>{a.fullName || a.email}</option>
            ))}
          </select>}
          <select aria-label="What" className={SELECT} value={filters.action} onChange={(e) => update({ action: e.target.value })}>
            <option value="">All actions</option>
            {AUDIT_ACTION_GROUPS.map((g) => (
              <optgroup key={g.prefix} label={g.label}>
                <option value={g.prefix}>All {g.label.toLowerCase()}</option>
                {(Object.keys(AUDIT_ACTION_LABELS) as AuditAction[]).filter((a) => a.startsWith(g.prefix)).map((a) => (
                  <option key={a} value={a}>{AUDIT_ACTION_LABELS[a]}</option>
                ))}
              </optgroup>
            ))}
          </select>
          {filters.target && (
            <button type="button" onClick={() => update({ target: "" })} className="inline-flex h-9 items-center gap-1.5 rounded-lg border bg-secondary px-3 text-sm">
              About {targetLabel || "one record"} ×
            </button>
          )}
        </>}
        canClear={filtered}
        onClear={() => reset({})}
      />

      <div className={table.wrap}>
        <table className={cn(table.table, "min-w-[980px]")}>
          <thead>
            <tr className={table.headRow}>
              <th className={table.th}>When</th>
              <th className={table.th}>Who</th>
              <th className={table.th}>What</th>
              <th className={table.th}>About</th>
              <th className={table.th}>Change</th>
              <th className={table.th}>Reason</th>
              {isSuper && <th className={table.th}><span className="sr-only">Restore</span></th>}
            </tr>
          </thead>
          <tbody>
            {(log.loading || log.error || rows.length === 0) && (
              <tr>
                <td colSpan={isSuper ? 7 : 6} className={cn(table.empty, log.error && "text-destructive")}>
                  {log.loading ? "Loading…" : log.error ? `Could not load the activity log: ${friendlyError(log.error)}` : filtered ? "Nothing matches these filters." : "Nothing has been logged yet."}
                </td>
              </tr>
            )}
            {!log.loading && !log.error && rows.map((e) => {
              const href = targetHref(e);
              const lines = changeLines(e);
              return (
                <tr key={e.id} className={table.row}>
                  <td className={`${table.td} whitespace-nowrap text-muted-foreground`}>{e.at ? formatDateTime(e.at) : "Just now"}</td>
                  <td className={table.td}>
                    <button type="button" className="hover:underline disabled:no-underline" disabled={!isSuper} onClick={() => update({ actor: e.actorId })} title={isSuper ? "Show only this person's actions" : undefined}>
                      {names.get(e.actorId) ?? "Unknown admin"}
                    </button>
                  </td>
                  <td className={table.td}>{AUDIT_ACTION_LABELS[e.action as AuditAction] ?? e.action}</td>
                  <td className={table.td}>
                    {href ? <Link href={href} className="font-medium hover:underline">{e.targetLabel || "Open"}</Link> : <span className="font-medium">{e.targetLabel || "—"}</span>}
                    {e.targetType !== "export" && (
                      <button type="button" className="ml-2 text-xs text-muted-foreground underline" onClick={() => update({ target: e.targetId })}>history</button>
                    )}
                  </td>
                  <td className={`${table.td} text-xs text-muted-foreground`}>
                    {lines.length === 0 ? "—" : lines.map((l) => <div key={l} className="max-w-[26rem] truncate" title={l}>{l}</div>)}
                  </td>
                  <td className={`${table.td} max-w-[16rem]`}>{e.reason ?? "—"}</td>
                  {isSuper && (
                    <td className={`${table.td} text-right`}>
                      <div className="inline-flex gap-2">
                        {canRestore(e) && <Button size="sm" variant="outline" onClick={() => { setNotice(null); setRestoring(e); }}>Restore</Button>}
                        {SENDING_ACTIONS.has(e.action) && (
                          <Button size="sm" variant="ghost" title="Withdraw what this sent donors and send a correction" onClick={() => { setNotice(null); setWithdrawing(e); }}>Withdraw notice…</Button>
                        )}
                      </div>
                    </td>
                  )}
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>
      {withdrawing && (
        <WithdrawFromLog entry={withdrawing} onCancel={() => setWithdrawing(null)} onDone={(m) => { setWithdrawing(null); setNotice(m); }} />
      )}
      {restoring && (
        <RestoreDialog
          entry={restoring}
          later={laterChanges(restoring, log.data)}
          names={names}
          onCancel={() => setRestoring(null)}
          onConfirm={async () => {
            try {
              await restoreEntry(restoring, me.id, names);
            } catch (err) {
              throw new Error(friendlyError(err, "Could not restore."));
            }
            setNotice(`Restored ${restoring.targetLabel || "the earlier values"}. The restore is at the top of the log.`);
            setRestoring(null);
          }}
        />
      )}
      {log.data.length >= LOADED && <p className="text-xs text-muted-foreground">Showing the newest {LOADED.toLocaleString("en-MY")} entries.</p>}
    </PageBody>
  );
}
