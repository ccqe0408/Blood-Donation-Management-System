"use client";
import { useMemo, useState } from "react";
import Link from "next/link";
import { useSearchParams } from "next/navigation";
import { ArrowUp, Pencil, Send } from "lucide-react";
import { collection, doc, query, where } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { useRequireAdmin } from "@/lib/auth/session";
import { APPEAL_STATUS_LABELS, APPEAL_TYPE_LABELS, URGENCY_LABELS, appealFromDoc, appealNumbers, closeAppeal, displayStatus, pledgeFromDoc } from "@/lib/data/appeals";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { ConfirmDialog } from "@/components/ui/confirm-dialog";
import { SendConfirmDialog } from "@/components/ui/send-confirm-dialog";
import { NoticesSentCard } from "@/components/notices/notices-sent-card";
import { CloseAppealDialog, CLOSE_REASONS, type CloseReason } from "@/components/emergency/close-appeal-dialog";
import {
  ALERT_RULES, editMode, higherUrgency, raiseUrgency, realertState, reminderMessage, reminderRecipients, sendReminder,
} from "@/lib/data/appeal-changes";
import { DetailField } from "@/components/ui/detail-field";
import { formatDate, formatDateTime } from "@/lib/utils/format";
import { PageHeader } from "@/components/ui/page-header";
import { friendlyError } from "@/lib/utils/errors";
import { useCrumb } from "@/components/nav/breadcrumb";
import { OwnerField } from "@/components/ui/owner-field";

export function AppealDetailClient({ id, notice }: { id: string | null; notice?: string | null }) {
  const admin = useRequireAdmin();
  const ref = useMemo(() => (id ? doc(firestore, "emergencyAppeals", id) : null), [id]);
  const { data: appeal, loading, error } = useFirestoreDoc(ref, (snap) => appealFromDoc(snap.id, snap.data()!));
  const pledgesQuery = useMemo(() => (id ? collection(firestore, "emergencyAppeals", id, "pledges") : null), [id]);
  const pledges = useFirestoreQuery(pledgesQuery, (d) => pledgeFromDoc(d.data()));
  // Donations recorded for this appeal, to show which pledges were kept.
  const donationsQuery = useMemo(
    () => (id ? query(collection(firestore, "donationRecords"), where("appealId", "==", id)) : null),
    [id],
  );
  const donations = useFirestoreQuery(donationsQuery, (d) => ({ userId: d.data().userId as string, status: d.data().status as string | undefined }));
  // Every appeal, to work out this one's number.
  const allQuery = useMemo(() => collection(firestore, "emergencyAppeals"), []);
  const all = useFirestoreQuery(allQuery, (d) => ({ id: d.id, createdAt: appealFromDoc(d.id, d.data()).createdAt }));
  const number = useMemo(() => (id ? appealNumbers(all.data).get(id) : undefined), [all.data, id]);
  // Admin names for the edit history.
  const adminsQuery = useMemo(() => collection(firestore, "admins"), []);
  const admins = useFirestoreQuery(adminsQuery, (d) => ({ id: d.id, name: (d.data().fullName as string | undefined) ?? "" }));
  const [confirming, setConfirming] = useState(false);
  // Closed as "sent by mistake": offer to withdraw its alerts at once.
  const [withdrawAlerts, setWithdrawAlerts] = useState(false);
  const [raising, setRaising] = useState(false);
  const [reminder, setReminder] = useState<string[] | null>(null);
  const [sending, setSending] = useState(false);
  const [sentTo, setSentTo] = useState<number | null>(null);
  const [busy, setBusy] = useState(false);
  const [actionError, setActionError] = useState<string | null>(null);

  useCrumb(appeal ? [number, appeal.bloodType, appeal.hospital].filter(Boolean).join(" · ") : null);

  if (loading) return <div className="p-8 text-muted-foreground">Loading…</div>;
  if (error) return <div className="p-8 text-destructive">Could not load the appeal: {friendlyError(error)}</div>;
  if (!appeal) return <div className="p-8 text-muted-foreground">Appeal not found</div>;

  const status = displayStatus(appeal);
  const donated = new Set(donations.data.filter((d) => d.status !== "cancelled").map((d) => d.userId));
  const sortedPledges = [...pledges.data].sort((a, b) => (a.plannedDate ?? "").localeCompare(b.plannedDate ?? ""));
  const pct = appeal.unitsNeeded > 0 ? Math.min(100, Math.round((appeal.unitsCollected / appeal.unitsNeeded) * 100)) : 0;

  const realert = realertState(appeal);
  const next = higherUrgency(appeal.urgency);
  const mode = editMode(appeal);
  const adminName = (uid: string) => admins.data.find((a) => a.id === uid)?.name || "An admin";

  async function prepareReminder() {
    if (!appeal) return;
    setBusy(true);
    setActionError(null);
    try {
      setReminder(await reminderRecipients(appeal));
    } catch (err) {
      setActionError(friendlyError(err, "Could not work out who to remind."));
    }
    setBusy(false);
  }

  async function remind() {
    if (!appeal || !reminder) return;
    setSending(true);
    try {
      await sendReminder(appeal, reminder);
      setSentTo(reminder.length);
    } catch (err) {
      setActionError(friendlyError(err, "Could not send the reminder."));
    }
    setReminder(null);
    setSending(false);
  }

  async function raise() {
    if (!appeal) return;
    setRaising(false);
    setBusy(true);
    setActionError(null);
    try {
      await raiseUrgency(appeal, admin.id);
    } catch (err) {
      setActionError(friendlyError(err, "Could not raise the urgency."));
    }
    setBusy(false);
  }

  async function close(reason: CloseReason, note: string) {
    if (!appeal) return;
    setConfirming(false);
    setBusy(true);
    setActionError(null);
    try {
      await closeAppeal(appeal, admin.id, [CLOSE_REASONS[reason], note.trim()].filter(Boolean).join(": "));
      if (reason === "mistake") setWithdrawAlerts(true);
    } catch (err) {
      setActionError(friendlyError(err, "Something went wrong."));
    }
    setBusy(false);
  }

  return (
    <div className="space-y-6 p-6 lg:p-8">
      <PageHeader title={`${appeal.bloodType} appeal`} description={number ? `${number} · ${appeal.hospital}` : appeal.hospital}
        back={{ href: "/emergency", label: "Appeals" }}
        actions={mode !== "none" && (
          <Button asChild variant="outline"><Link href={`/emergency/edit?id=${appeal.id}`}><Pencil />Edit</Link></Button>
        )}
      />

      {notice?.startsWith("edited") && sentTo === null && (
        <div role="status" className="flex flex-wrap items-center gap-3 rounded-lg border bg-card px-4 py-3 text-sm">
          <span className="flex-1">
            {notice === "edited-not-notified"
              ? "Changes saved, but the donors who pledged could not be told. Check your connection and tell them another way if needed."
              : "Changes saved."}
            {realert.allowed && " Notify donors again?"}
          </span>
          {realert.allowed && <Button size="sm" disabled={busy} onClick={prepareReminder}><Send />Notify again</Button>}
        </div>
      )}

      <div className="grid grid-cols-[minmax(0,1fr)] gap-4 lg:grid-cols-3 items-start">
        <Card className="lg:col-span-2">
          <CardContent className="p-6 space-y-5">
            <div className="flex flex-wrap items-center gap-4">
              <div className="rounded-2xl bg-destructive px-6 py-3">
                <p className="text-2xl font-bold text-destructive-foreground">{appeal.bloodType} Needed</p>
              </div>
              <div>
                <p className="text-xs text-muted-foreground mb-1">Donors who can give</p>
                <div className="flex flex-wrap gap-2">
                  {appeal.compatibleBloodTypes.map((t) => (
                    <span key={t} className="rounded-full border px-2.5 py-0.5 text-xs">{t}</span>
                  ))}
                </div>
              </div>
            </div>

            <div>
              <div className="h-3 rounded-full bg-muted overflow-hidden">
                <div className="h-full bg-destructive" style={{ width: `${pct}%` }} />
              </div>
              <p className="mt-1 text-sm">
                <span className="font-semibold">{appeal.unitsCollected}</span> of {appeal.unitsNeeded} units donated
                <span className="text-muted-foreground"> · {pledges.data.length} pledged</span>
              </p>
            </div>

            <div className="grid gap-4 sm:grid-cols-2">
              {number && <DetailField label="Appeal number" value={number} />}
              <DetailField label="Blood bank" value={appeal.hospital} />
              <DetailField label="Type" value={APPEAL_TYPE_LABELS[appeal.appealType]} />
              <DetailField label="Urgency" value={URGENCY_LABELS[appeal.urgency]} />
              <DetailField label="Deadline" value={formatDateTime(appeal.expiredAt)} />
              <DetailField label="Address" value={appeal.hospitalAddress} className="sm:col-span-2" />
              <DetailField label="Blood bank phone" value={appeal.bankPhone || "Not filled in"} />
              <DetailField label="Donation hours" value={appeal.hoursEn ? <>{appeal.hoursEn}{appeal.hoursMs && <><br />{appeal.hoursMs}</>}</> : "Not filled in"} />
              <DetailField label="Status" value={APPEAL_STATUS_LABELS[status]} />
              <DetailField label="Created" value={formatDateTime(appeal.createdAt)} />
              <DetailField label="Owner" value={<OwnerField item={{ kind: "appeal", id: appeal.id, label: `${appeal.bloodType} appeal · ${appeal.hospital}`, ownerId: appeal.ownerId }} />} />
              {appeal.closedAt && <DetailField label="Closed" value={formatDateTime(appeal.closedAt)} />}
              {appeal.description && <DetailField label="Notes for donors" value={appeal.description} className="sm:col-span-2" />}
            </div>

            <p className="text-xs text-muted-foreground border-t pt-3">
              Donations count towards this appeal when they are recorded from the appeal in the mobile admin app.
            </p>

            {status === "active" && (
              <div className="space-y-2 rounded-lg border bg-background px-4 py-3">
                <div className="flex flex-wrap items-center gap-2">
                  <p className="flex-1 text-sm">
                    <span className="font-medium">Donor alerts</span>
                    <span className="text-muted-foreground"> · last sent {formatDateTime(appeal.lastAlertAt)} · {realert.sent} of {realert.max} sent</span>
                  </p>
                  {next && (
                    <Button variant="outline" size="sm" disabled={busy} onClick={() => setRaising(true)}>
                      <ArrowUp />Raise to {URGENCY_LABELS[next]}
                    </Button>
                  )}
                  <Button size="sm" disabled={busy || !realert.allowed} onClick={prepareReminder}><Send />Notify again</Button>
                </div>
                {!realert.allowed && (
                  <p className="text-xs text-muted-foreground">
                    {realert.reason}{realert.nextAt && ` Next possible ${formatDateTime(realert.nextAt.toISOString())}.`}
                  </p>
                )}
                {sentTo !== null && <p role="status" className="text-xs text-ok">Reminder sent to {sentTo} {sentTo === 1 ? "donor" : "donors"}.</p>}
              </div>
            )}

            {actionError && <p className="text-sm text-destructive" role="alert">{actionError}</p>}

            {status === "active" && (
              <div className="flex justify-end">
                <Button variant="outline" className="text-destructive border-destructive" disabled={busy} onClick={() => setConfirming(true)}>
                  Close Appeal
                </Button>
              </div>
            )}
          </CardContent>
        </Card>

        <Card>
          <CardContent className="p-4 text-sm">
            <p className="font-semibold mb-2">Donors who pledged ({pledges.data.length})</p>
            {pledges.loading && <p className="text-muted-foreground">Loading…</p>}
            {!pledges.loading && pledges.data.length === 0 && <p className="text-muted-foreground">No donors have pledged yet.</p>}
            {sortedPledges.map((p) => (
              <div key={p.userId} className="flex items-center justify-between gap-2 border-b last:border-0 py-1.5">
                <div className="min-w-0">
                  <p className="truncate">{p.fullName || "Donor"} · {p.bloodType}</p>
                  {p.plannedDate && <p className="text-xs text-muted-foreground">Plans to come {formatDate(p.plannedDate)}</p>}
                </div>
                {donated.has(p.userId) && (
                  <span className="shrink-0 rounded-full bg-green-100 px-2 py-0.5 text-xs font-medium text-green-700">Donated</span>
                )}
              </div>
            ))}
          </CardContent>
        </Card>

        <Card className="lg:col-start-3">
          <CardContent className="p-4 text-sm">
            <NoticesSentCard
              relatedId={appeal.id}
              about={{ targetType: "appeal", targetLabel: `${appeal.bloodType} appeal · ${appeal.hospital}` }}
              canWithdraw={admin.role === "super_admin" || appeal.ownerId === admin.id}
              withdrawAll={withdrawAlerts}
              onWithdrawAllHandled={() => setWithdrawAlerts(false)}
            />
          </CardContent>
        </Card>

        {appeal.edits.length > 0 && (
          <Card className="lg:col-start-3">
            <CardContent className="p-4 text-sm">
              <p className="font-semibold mb-2">Edit history</p>
              <ol className="space-y-2">
                {[...appeal.edits].reverse().map((e, i) => (
                  <li key={i} className="border-b last:border-0 pb-2">
                    <p className="text-xs text-muted-foreground">{formatDateTime(e.at)} · {adminName(e.by)}</p>
                    <ul>{e.changes.map((c) => <li key={c}>{c}</li>)}</ul>
                  </li>
                ))}
              </ol>
            </CardContent>
          </Card>
        )}
      </div>

      <ConfirmDialog
        open={raising}
        title={`Raise to ${next ? URGENCY_LABELS[next] : ""}?`}
        description={next ? `Donors will see this appeal as ${URGENCY_LABELS[next].toLowerCase()}. Alerts may then go every ${ALERT_RULES[next].cooldownHours} hours, up to ${ALERT_RULES[next].maxAlerts} in all, and you can send one straight away. Urgency can be lowered again by editing the appeal.` : ""}
        confirmLabel="Raise urgency"
        onConfirm={raise}
        onCancel={() => setRaising(false)}
      />

      <SendConfirmDialog
        open={reminder !== null}
        title="Send a reminder?"
        backLabel="Cancel"
        sending={sending}
        confirmLabel="Confirm and send"
        onBack={() => setReminder(null)}
        onConfirm={remind}
        audience={reminder && reminder.length === 0
          ? "No donors to remind right now; it still counts as one of the alerts."
          : `About ${reminder?.length ?? 0} ${reminder?.length === 1 ? "donor" : "donors"} will be reminded.`}
        rows={[
          { label: "Message", value: <><span className="font-medium">{reminderMessage(appeal).title}</span><br />{reminderMessage(appeal).body}</> },
          { label: "Urgency", value: URGENCY_LABELS[appeal.urgency] },
          { label: "Alerts", value: `This will be ${realert.sent + 1} of ${realert.max}` },
          { label: "Left out", value: "Donors who pledged or already gave for this appeal" },
        ]}
      />

      {confirming && <CloseAppealDialog onConfirm={close} onCancel={() => setConfirming(false)} />}
    </div>
  );
}

/** Reads the id from ?id= (see the route's page.tsx for why). */
export function AppealDetailClientFromUrl() {
  const params = useSearchParams();
  return <AppealDetailClient id={params.get("id")} notice={params.get("notice")} />;
}
