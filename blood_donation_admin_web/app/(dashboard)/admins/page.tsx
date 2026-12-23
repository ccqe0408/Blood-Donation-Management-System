"use client";
import { Suspense, useMemo, useState } from "react";
import Link from "next/link";
import { collection, doc } from "firebase/firestore";
import { AlertTriangle, Plus } from "lucide-react";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { useOpenReports } from "@/lib/hooks/use-open-reports";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import { useRequireAdmin } from "@/lib/auth/session";
import { useUrlFilters } from "@/lib/hooks/use-url-filters";
import { sortRows, useSort } from "@/lib/hooks/use-sort";
import {
  activeSuperAdmins, adminFromDoc, createAdminAccount, invitePending, longUnused, resendInvite, sendAdminPasswordReset,
  setAdminActive, setAdminEmailDomain, sortedAdmins, updateAdmin, IDLE_DAYS, type AdminRecord,
} from "@/lib/data/admins";
import { appealFromDoc, displayStatus } from "@/lib/data/appeals";
import { derivedStatus, eventFromDoc } from "@/lib/data/events";
import { transferAll, type Owned } from "@/lib/data/owners";
import { ROLE_LABELS, type AdminRole } from "@/lib/models/admin";
import { formatDate, formatDateTime, timeAgo } from "@/lib/utils/format";
import { friendlyError } from "@/lib/utils/errors";
import { cn } from "@/lib/utils/cn";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { ListToolbar } from "@/components/ui/list-toolbar";
import { PageBody, PageHeader, SegmentedTabs, SortableTh, StatusBadge, table } from "@/components/ui/page-header";
import { CreateAdminDialog } from "@/components/admins/create-admin-dialog";
import { EditAdminDialog } from "@/components/admins/edit-admin-dialog";
import { DeactivateAdminDialog } from "@/components/admins/deactivate-admin-dialog";
import { ContactSetting } from "@/components/admins/contact-setting";
import { RoleTable } from "@/components/admins/role-table";

type Tab = "active" | "inactive";
type SortKey = "name" | "email" | "role" | "last" | "created";
const DEFAULTS = { tab: "active", q: "", role: "" };
const SELECT = "h-9 rounded-lg border border-input bg-card px-3 text-sm shadow-[0_1px_2px_rgba(17,17,19,0.04)]";

export default function AdminManagementPage() {
  return (
    <Suspense fallback={<div className="p-8 text-muted-foreground">Loading…</div>}>
      <AdminManagement />
    </Suspense>
  );
}

function AdminManagement() {
  const me = useRequireAdmin();
  const viewAsSuper = me.role === "super_admin";
  const { filters, update, reset } = useUrlFilters(DEFAULTS);
  const tab: Tab = filters.tab === "inactive" ? "inactive" : "active";
  const { sort, toggle } = useSort<SortKey>();

  const adminsQuery = useMemo(() => collection(firestore, "admins"), []);
  const eventsQuery = useMemo(() => collection(firestore, "events"), []);
  const appealsQuery = useMemo(() => collection(firestore, "emergencyAppeals"), []);
  const settingsRef = useMemo(() => doc(firestore, "settings", "console"), []);
  const { data: admins, loading, error } = useFirestoreQuery(adminsQuery, (d) => adminFromDoc(d.id, d.data()));
  const events = useFirestoreQuery(eventsQuery, (d) => eventFromDoc(d.id, d.data()));
  const appeals = useFirestoreQuery(appealsQuery, (d) => appealFromDoc(d.id, d.data()));
  const openReports = useOpenReports();
  const settings = useFirestoreDoc(settingsRef, (snap) => snap.data() ?? {});
  const domain = String((settings.data as { adminEmailDomain?: string } | null)?.adminEmailDomain ?? "");

  const [creating, setCreating] = useState(false);
  const [editingAdmin, setEditingAdmin] = useState<AdminRecord | null>(null);
  const [togglingAdmin, setTogglingAdmin] = useState<AdminRecord | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const names = useMemo(() => new Map(admins.map((a) => [a.id, a.fullName || a.email])), [admins]);
  const supers = activeSuperAdmins(admins);
  const now = useMemo(() => new Date(), []);

  // Running events, open appeals and unanswered donor reports each admin looks after, for the hand-over before switching off.
  const ownedBy = useMemo(() => {
    const m = new Map<string, Owned[]>();
    const add = (o: Owned) => m.set(o.ownerId, [...(m.get(o.ownerId) ?? []), o]);
    for (const e of events.data) {
      const s = derivedStatus(e);
      if (s === "upcoming" || s === "ongoing") add({ kind: "event", id: e.id, label: `${e.name} · ${formatDate(e.startTime)}`, ownerId: e.ownerId });
    }
    for (const a of appeals.data) {
      if (displayStatus(a) === "active") add({ kind: "appeal", id: a.id, label: `${a.bloodType} appeal · ${a.hospital}`, ownerId: a.ownerId });
    }
    for (const { report, record, ownerId } of openReports.data) {
      if (!ownerId) continue;
      const about = record ? ` · ${record.eventName} ${formatDate(record.donationDate)}` : "";
      add({ kind: "report", id: report.id, label: `Report from ${record?.donorName ?? "a donor"}${about}`, ownerId });
    }
    return m;
  }, [events.data, appeals.data, openReports.data]);

  const counts = { active: admins.filter((a) => a.active).length, inactive: admins.filter((a) => !a.active).length };
  const rows = useMemo(() => {
    const q = filters.q.trim().toLowerCase();
    const shown = sortedAdmins(admins).filter((a) =>
      (tab === "active") === a.active &&
      (!filters.role || a.role === filters.role) &&
      (!q || a.fullName.toLowerCase().includes(q) || a.email.toLowerCase().includes(q)));
    const rank = { super_admin: 0, admin: 1, staff: 2 } as const;
    return sortRows(shown, sort, {
      name: (a) => a.fullName,
      email: (a) => a.email,
      role: (a) => rank[a.role],
      last: (a) => a.lastLoginAt ?? "",
      created: (a) => a.createdAt ?? "",
    });
  }, [admins, tab, filters.role, filters.q, sort]);

  async function handleCreate(data: { fullName: string; email: string; role: AdminRole }) {
    await createAdminAccount(data, me.id);
    setCreating(false);
    setNotice(`Invitation sent to ${data.email}. ${data.fullName} sets their own password from the email.`);
  }

  async function handleEditSave(data: { fullName: string; role: AdminRole }) {
    if (!editingAdmin) return;
    await updateAdmin(editingAdmin, data);
    setEditingAdmin(null);
  }

  async function handleToggle(input: { reason: string; handTo: string | null }) {
    if (!togglingAdmin) return;
    const target = togglingAdmin;
    if (input.handTo) await transferAll(ownedBy.get(target.id) ?? [], input.handTo, names);
    await setAdminActive(target, !target.active, { adminId: me.id, reason: input.reason });
    setTogglingAdmin(null);
    setNotice(target.active
      ? `${target.fullName}'s account is switched off.${input.handTo ? ` Their work was handed to ${names.get(input.handTo)}.` : ""}`
      : `${target.fullName}'s account is switched back on.`);
  }

  const columns = viewAsSuper ? 6 : 5;
  return (
    <PageBody>
      <PageHeader
        title="Admin Management"
        description={viewAsSuper
          ? "Invite admins, change roles and switch accounts off. One person, one account: for a new person, invite a new account."
          : "Read-only: ask a super admin to manage accounts."}
        actions={viewAsSuper && <Button onClick={() => setCreating(true)}><Plus />Invite admin</Button>}
      />

      {viewAsSuper && supers === 1 && (
        <div className="flex items-start gap-2.5 rounded-lg border border-[#EBCB9F] bg-[#FFF7EC] px-4 py-3 text-sm" role="status">
          <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-wait" aria-hidden />
          <span><span className="font-medium">Add a second super admin.</span> With only one, no one can manage admin accounts if that person is away or loses access.</span>
        </div>
      )}
      {notice && <p className="rounded-md border bg-secondary px-4 py-2.5 text-sm" role="status">{notice}</p>}
      {error && <p className="text-sm text-destructive">Could not load admins: {friendlyError(error)}</p>}

      <ListToolbar
        tabs={<SegmentedTabs label="Account status" value={tab} onChange={(t) => update({ tab: t })} options={[
          { value: "active" as Tab, label: "Active", count: counts.active },
          { value: "inactive" as Tab, label: "Switched off", count: counts.inactive },
        ]} />}
        count={rows.length === 1 ? "1 account" : `${rows.length} accounts`}
        search={{ label: "Search admins", placeholder: "Search name or email", value: filters.q, onChange: (q) => update({ q }) }}
        filters={
          <select aria-label="Role" className={SELECT} value={filters.role} onChange={(e) => update({ role: e.target.value })}>
            <option value="">All roles</option>
            {(Object.keys(ROLE_LABELS) as AdminRole[]).map((r) => <option key={r} value={r}>{r === "staff" ? "Staff" : ROLE_LABELS[r]}</option>)}
          </select>
        }
        canClear={filters.q !== "" || filters.role !== ""}
        onClear={() => reset({ tab })}
      />

      <div className={table.wrap}>
        <table className={cn(table.table, "min-w-[900px]")}>
          <thead>
            <tr className={table.headRow}>
              <SortableTh label="Name" sortKey="name" sort={sort} onSort={toggle} />
              <SortableTh label="Email" sortKey="email" sort={sort} onSort={toggle} />
              <SortableTh label="Role" sortKey="role" sort={sort} onSort={toggle} />
              <SortableTh label={tab === "active" ? "Last sign-in" : "Switched off"} sortKey="last" sort={sort} onSort={toggle} />
              <SortableTh label="Added" sortKey="created" sort={sort} onSort={toggle} />
              {viewAsSuper && <th className={`${table.th} text-right`}>Actions</th>}
            </tr>
          </thead>
          <tbody>
            {(loading || rows.length === 0) && (
              <tr><td colSpan={columns} className={table.empty}>{loading ? "Loading…" : tab === "active" ? "No accounts match." : "No switched-off accounts."}</td></tr>
            )}
            {!loading && rows.map((admin) => {
              const isSelf = admin.id === me.id;
              const pending = invitePending(admin);
              const idle = longUnused(admin, now);
              return (
                <tr key={admin.id} className={cn(table.row, !admin.active && "text-muted-foreground")}>
                  <td className={table.td}>
                    <div className="flex items-center gap-3">
                      <span className="grid h-8 w-8 shrink-0 place-items-center rounded-full bg-secondary text-xs font-semibold" aria-hidden>
                        {admin.fullName.charAt(0).toUpperCase() || "?"}
                      </span>
                      <span>
                        <span className={cn("font-medium", !admin.active && "font-normal")}>{admin.fullName || "(no name)"}</span>
                        {isSelf && <span className="ml-2 text-xs font-normal text-muted-foreground">You</span>}
                        {admin.active && pending && <span className="mt-0.5 block"><StatusBadge tone="wait">Invited, password not set yet</StatusBadge></span>}
                        {idle && <span className="mt-0.5 block"><StatusBadge tone="wait">Not used for {IDLE_DAYS}+ days · consider switching off</StatusBadge></span>}
                      </span>
                    </div>
                  </td>
                  <td className={`${table.td} text-muted-foreground`}>{admin.email}</td>
                  <td className={table.td}>{admin.role === "staff" ? "Staff" : ROLE_LABELS[admin.role]}</td>
                  <td className={`${table.td} whitespace-nowrap`}>
                    {admin.active
                      ? admin.lastLoginAt ? <span title={formatDateTime(admin.lastLoginAt)}>{timeAgo(admin.lastLoginAt, now)}</span> : <span className="text-muted-foreground" title="Sign-ins are recorded from 18 Dec 2026">{invitePending(admin) ? "Never" : "Not recorded yet"}</span>
                      : <span>
                          {admin.deactivatedAt ? formatDate(admin.deactivatedAt) : "—"}
                          {admin.deactivationReason && <span className="block max-w-[18rem] truncate text-xs" title={admin.deactivationReason}>{admin.deactivationReason}</span>}
                        </span>}
                  </td>
                  <td className={`${table.td} whitespace-nowrap text-muted-foreground`}>
                    {admin.createdAt ? formatDate(admin.createdAt) : "—"}
                    {admin.createdBy && names.get(admin.createdBy) && <span className="block text-xs">by {names.get(admin.createdBy)}</span>}
                  </td>
                  {viewAsSuper && (
                    <td className={`${table.td} text-right`}>
                      <div className="inline-flex gap-2">
                        <Button size="sm" variant="ghost" asChild><Link href={`/activity?actor=${admin.id}`}>Activity</Link></Button>
                        {!isSelf && <Button size="sm" variant="outline" onClick={() => setEditingAdmin(admin)}>Edit</Button>}
                        {!isSelf && (
                          <Button size="sm" variant="outline" onClick={() => setTogglingAdmin(admin)}>
                            {admin.active ? "Switch off" : "Switch on"}
                          </Button>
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

      <details className="rounded-xl border bg-card">
        <summary className="cursor-pointer px-5 py-3 text-sm font-medium">What each role can do</summary>
        <div className="border-t px-2 pb-2"><RoleTable /></div>
      </details>

      {viewAsSuper && <DomainSetting domain={domain} adminId={me.id} loading={settings.loading} />}
      {viewAsSuper && <ContactSetting />}

      <CreateAdminDialog key={creating ? "open" : "closed"} open={creating} domain={domain} onCreate={handleCreate} onCancel={() => setCreating(false)} />
      <EditAdminDialog
        key={editingAdmin?.id ?? "none"}
        admin={editingAdmin}
        onSave={handleEditSave}
        onSendEmail={(a) => (invitePending(a) ? resendInvite(a) : sendAdminPasswordReset(a))}
        onCancel={() => setEditingAdmin(null)}
      />
      {togglingAdmin && (
        <DeactivateAdminDialog
          admin={togglingAdmin}
          owned={togglingAdmin.active ? ownedBy.get(togglingAdmin.id) ?? [] : []}
          others={admins.filter((a) => a.active && a.role !== "staff" && a.id !== togglingAdmin.id).sort((a, b) => a.fullName.localeCompare(b.fullName))}
          onConfirm={(input) => handleToggle(input).catch((err) => { throw new Error(friendlyError(err, "Could not change the account.")); })}
          onCancel={() => setTogglingAdmin(null)}
        />
      )}
    </PageBody>
  );
}

/** Optional: only emails at the organisation's domain can be added as admins (off for the demo). */
function DomainSetting({ domain, adminId, loading }: { domain: string; adminId: string; loading: boolean }) {
  const [value, setValue] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const shown = value ?? domain;

  async function save(next: string) {
    setBusy(true);
    setError(null);
    setMessage(null);
    try {
      await setAdminEmailDomain(next, adminId, domain);
      setValue(null);
      setMessage(next ? `Only @${next.trim().toLowerCase().replace(/^@/, "")} emails can be added from now on.` : "Any email can be added.");
    } catch (err) {
      setError(friendlyError(err, "Could not save the setting."));
    } finally {
      setBusy(false);
    }
  }

  return (
    <Card className="overflow-hidden">
      <div className="px-6 py-5">
        <h2 className="text-base font-semibold">Admin email domain</h2>
        <p className="text-sm text-muted-foreground">
          {domain ? `Only @${domain} emails can be added as admins.` : "Off: any email can be added as an admin."} Existing accounts are not affected.
        </p>
      </div>
      <form
        className="flex flex-wrap items-center gap-2 border-t px-6 py-4"
        onSubmit={(e) => { e.preventDefault(); void save(shown); }}
      >
        <span className="text-sm text-muted-foreground">@</span>
        <Input aria-label="Email domain" value={shown} onChange={(e) => setValue(e.target.value)} placeholder="pdn.gov.my" className="max-w-xs" disabled={loading} />
        <Button type="submit" disabled={busy || loading || shown.trim().toLowerCase().replace(/^@/, "") === domain}>Save</Button>
        {domain && <Button type="button" variant="outline" disabled={busy} onClick={() => save("")}>Turn off</Button>}
        {message && <p className="w-full text-sm text-ok" role="status">{message}</p>}
        {error && <p className="w-full text-sm text-destructive" role="alert">{error}</p>}
      </form>
    </Card>
  );
}
