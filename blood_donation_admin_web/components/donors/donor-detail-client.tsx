"use client";
import { useMemo, useState } from "react";
import { useSearchParams } from "next/navigation";
import { collection, doc, query, where } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { CURRENT_PRIVACY_NOTICE, calculateAge, donationSummary, donorFromDoc } from "@/lib/data/donors";
import { canEditDonation, donationFromDoc } from "@/lib/data/donations";
import { limitFromDoc } from "@/lib/data/donor-limits";
import { appealFromDoc } from "@/lib/data/appeals";
import { DonationDetailDialog } from "@/components/donations/donation-detail-dialog";
import { CANCEL_DEFERRAL_HINT, canCancelDeferral, cancelDeferral, deferralApplies, deferralFromDoc, type DeferralRecord } from "@/lib/data/deferrals";
import { donorEligibility, papersToCheck } from "@/lib/data/eligibility";
import { applyLabBloodTypes, labKind, phoneLinks, setDonorActive } from "@/lib/data/donor-actions";
import { AUDIT_ACTION_LABELS, auditEntryFromDoc, recordActivity, type AuditAction } from "@/lib/data/audit-log";
import { BLOOD_TYPES } from "@/lib/utils/blood-type-colors";
import { formatDateTime } from "@/lib/utils/format";
import { Button } from "@/components/ui/button";
import { ReasonDialog } from "@/components/ui/reason-dialog";
import { StatusBadge } from "@/components/ui/page-header";
import { FlaskConical, MessageCircle, Phone, UserX, UserCheck, Undo2 } from "lucide-react";
import { useRequireAdmin } from "@/lib/auth/session";
import { Card, CardContent, CardHeader, CardTitle } from "@/components/ui/card";
import { DetailField } from "@/components/ui/detail-field";
import { ConfirmDialog } from "@/components/ui/confirm-dialog";
import { formatId, maskId } from "@/lib/utils/donor-identity";
import { formatDate } from "@/lib/utils/format";
import { friendlyError } from "@/lib/utils/errors";
import { useCrumb } from "@/components/nav/breadcrumb";

export function DonorDetailClient({ id }: { id: string | null }) {
  const me = useRequireAdmin();
  const [cancelling, setCancelling] = useState<DeferralRecord | null>(null);
  const [actionError, setActionError] = useState<string | null>(null);
  // The full IC / passport number stays hidden unless staff ask for it (PDPA).
  const [showId, setShowId] = useState(false);
  // The staff action being taken, and the lab blood type being entered.
  const [action, setAction] = useState<null | "lab" | "undo" | "deactivate" | "reactivate">(null);
  const [labType, setLabType] = useState("");
  const [notice, setNotice] = useState<string | null>(null);
  const logQuery = useMemo(
    () => (id ? query(collection(firestore, "auditLog"), where("targetId", "==", id)) : null),
    [id],
  );
  const log = useFirestoreQuery(logQuery, (d) => auditEntryFromDoc(d.id, d.data()));
  const changes = useMemo(() => [...log.data].sort((a, b) => (b.at ?? "").localeCompare(a.at ?? "")), [log.data]);
  const donorRef = useMemo(() => (id ? doc(firestore, "users", id) : null), [id]);
  const historyQuery = useMemo(
    () => (id ? query(collection(firestore, "donationRecords"), where("userId", "==", id)) : null),
    [id],
  );
  const deferralsQuery = useMemo(
    () => (id ? query(collection(firestore, "deferrals"), where("userId", "==", id)) : null),
    [id],
  );
  const { data: donor, loading, error } = useFirestoreDoc(donorRef, (snap) => donorFromDoc(snap.id, snap.data()!));
  const identity = donor?.identityId ?? null;
  const limitRef = useMemo(() => (identity ? doc(firestore, "donorLimits", identity) : null), [identity]);
  const limit = useFirestoreDoc(limitRef, (snap) => limitFromDoc(snap.data()));
  const records = useFirestoreQuery(historyQuery, (d) => ({ id: d.id, data: d.data() }));
  const deferralRows = useFirestoreQuery(deferralsQuery, (d) => deferralFromDoc(d.id, d.data()));
  const deferrals = useMemo(
    () => [...deferralRows.data].sort((a, b) => (b.createdAt ?? "").localeCompare(a.createdAt ?? "")),
    [deferralRows.data],
  );

  const history = useMemo(() => {
    const lookup = new Map(donor ? [[donor.id, { fullName: donor.fullName, bloodNo: donor.bloodNo }]] : []);
    return records.data
      .map((r) => donationFromDoc(r.id, r.data, lookup))
      .sort((a, b) => b.donationDate.localeCompare(a.donationDate));
  }, [records.data, donor]);

  // A donation opened from the history, with what its detail dialog needs.
  const [selectedId, setSelectedId] = useState<string | null>(null);
  const selected = history.find((r) => r.id === selectedId) ?? null;
  const adminsQuery = useMemo(() => collection(firestore, "admins"), []);
  const admins = useFirestoreQuery(adminsQuery, (d) => [d.id, (d.data().fullName as string | undefined) || d.id] as const);
  const adminNames = useMemo(() => new Map(admins.data), [admins.data]);
  const selectedAppealId = useMemo(
    () => history.find((r) => r.id === selectedId)?.appealId ?? null,
    [history, selectedId],
  );
  const appealRef = useMemo(
    () => (selectedAppealId ? doc(firestore, "emergencyAppeals", selectedAppealId) : null),
    [selectedAppealId],
  );
  const appeal = useFirestoreDoc(appealRef, (snap) => appealFromDoc(snap.id, snap.data()!));

  useCrumb(donor ? `${donor.bloodNo} · ${donor.fullName}` : null);

  if (loading) return <div className="p-8 text-muted-foreground">Loading…</div>;
  if (error) return <div className="p-8 text-destructive">Could not load the donor: {friendlyError(error)}</div>;
  if (!donor) {
    return <div className="p-8 text-muted-foreground">Donor not found</div>;
  }

  const { totalVolumeMl, lastDonation } = donationSummary(history);
  const age = calculateAge(donor.dateOfBirth);
  // Switched off here, or under an earlier account with the same IC or passport.
  const switchedOff = donor.accountStatus === "deactivated" || limit.data?.deactivated === true;
  const eligibility = donorEligibility({
    bloodType: donor.bloodType, dateOfBirth: donor.dateOfBirth, weightKg: donor.weightKg, records: history, deferrals,
    deactivated: switchedOff, limit: limit.data,
  });
  const papers = papersToCheck(donor.dateOfBirth);
  const counted = history.filter((r) => r.status !== "cancelled");
  const firstDonation = counted.length ? counted[counted.length - 1] : null;
  const phone = phoneLinks(donor.mobile);
  const isManager = me.role !== "staff";
  const kind = labKind(donor);
  const eligibilityTone = { can: "ok", recovering: "wait", deferred: "crimson", not_eligible: "muted", deactivated: "muted" } as const;

  async function saveLab(reason: string) {
    await applyLabBloodTypes([{ donor: donor!, bloodType: labType, kind }], { adminId: me.id, reason });
    setAction(null);
    setNotice(kind === "correct" ? `Blood type corrected to ${labType}; ${donor!.fullName} has been told.` : `Lab blood type ${labType} saved; ${donor!.fullName} has been told.`);
  }
  async function undoLab(reason: string) {
    const back = donor!.selfReportedBloodType ?? donor!.bloodType;
    await applyLabBloodTypes([{ donor: donor!, bloodType: back, kind: "undo" }], { adminId: me.id, reason });
    setAction(null);
    setNotice(`Lab confirmation withdrawn; the profile shows ${back} as entered by the donor until the lab result is in.`);
  }
  async function changeActive(reason: string) {
    const active = action === "reactivate";
    await setDonorActive(donor!, active, { adminId: me.id, reason });
    setAction(null);
    setNotice(active ? "Account reactivated; the donor has been told." : "Account deactivated; the donor will get no more notices. Their records are kept.");
  }

  async function confirmCancelDeferral() {
    const deferral = cancelling;
    setCancelling(null);
    if (!deferral) return;
    setActionError(null);
    try {
      await cancelDeferral(deferral, me.id, donor!.fullName);
    } catch (err) {
      setActionError(friendlyError(err, "Could not cancel the deferral."));
    }
  }

  return (
    <div className="space-y-6 p-6 lg:p-8">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div className="flex items-center gap-4">
          <div className="h-14 w-14 shrink-0 rounded-full flex items-center justify-center text-lg font-semibold bg-crimson-soft text-crimson">
            {donor.bloodType || "?"}
          </div>
          <div>
            <h1 className="text-2xl font-semibold tracking-[-0.02em]">{donor.fullName}</h1>
            <p className="text-sm text-muted-foreground">{donor.bloodNo}</p>
          </div>
        </div>
        <div className="flex flex-wrap gap-2">
          <Button variant="outline" onClick={() => { setLabType(donor.bloodType); setAction("lab"); }}>
            <FlaskConical />{kind === "correct" ? "Correct lab blood type" : "Enter lab blood type"}
          </Button>
          {donor.bloodTypeConfirmed && (
            <Button variant="outline" onClick={() => setAction("undo")}><Undo2 />Undo lab confirmation</Button>
          )}
          {isManager && (switchedOff
            ? <Button variant="outline" onClick={() => setAction("reactivate")}><UserCheck />Reactivate account</Button>
            : <Button variant="outline" onClick={() => setAction("deactivate")}><UserX />Deactivate account</Button>)}
        </div>
      </div>

      {notice && <p className="rounded-md border bg-secondary px-4 py-2.5 text-sm" role="status">{notice}</p>}
      {actionError && <p className="text-sm text-destructive" role="alert">{actionError}</p>}

      <Card>
        <CardContent className="grid gap-x-6 gap-y-4 p-5 sm:grid-cols-2 xl:grid-cols-5">
          <div className="sm:col-span-2 xl:col-span-2">
            <p className="text-xs text-muted-foreground">Eligibility</p>
            {records.loading || deferralRows.loading || limit.loading ? <p className="mt-1 text-sm text-muted-foreground">Checking…</p> : (
              <>
                <div className="mt-1"><StatusBadge tone={eligibilityTone[eligibility.status]}>{eligibility.label}</StatusBadge></div>
                <p className="mt-1.5 text-sm text-muted-foreground">
                  {eligibility.status === "can"
                    ? "Meets the PDN age and weight rules, is not deferred and is past the recovery period of the last donation."
                    : eligibility.status === "deactivated" && donor.accountStatus !== "deactivated"
                      ? "An earlier account with this IC or passport was deactivated. Cannot book, pledge or donate; gets no event or appeal notices."
                    : eligibility.status === "deactivated"
                      ? `Deactivated${donor.deactivatedAt ? ` ${formatDate(donor.deactivatedAt)}` : ""}${donor.deactivationReason ? ` · ${donor.deactivationReason}` : ""}. Gets no notices; records are kept.`
                      : `${eligibility.detail} Cannot book events or pledge to appeals until then.`}
                </p>
                {eligibility.status === "can" && papers.map((p) => <p key={p} className="mt-1 text-sm text-amber-700">{p}</p>)}
              </>
            )}
          </div>
          <div>
            <p className="text-xs text-muted-foreground">Blood type</p>
            {donor.bloodTypeConfirmed ? (
              <p className="mt-1 text-sm"><span className="font-semibold">{donor.bloodType}</span> · Lab confirmed ✓
                <span className="block text-xs text-muted-foreground">
                  {donor.bloodTypeConfirmedAt ? formatDate(donor.bloodTypeConfirmedAt) : ""}{donor.bloodTypeConfirmedBy ? ` by ${adminNames.get(donor.bloodTypeConfirmedBy) ?? "an admin"}` : ""}
                </span>
              </p>
            ) : (
              <p className="mt-1 text-sm text-muted-foreground"><span className="font-semibold text-foreground">{donor.bloodType || "—"}</span> · Self-reported</p>
            )}
          </div>
          <div>
            <p className="text-xs text-muted-foreground">Donations</p>
            <p className="mt-1 text-sm"><span className="font-semibold">{counted.length}</span> · {totalVolumeMl.toLocaleString("en-MY")} ml</p>
          </div>
          <div>
            <p className="text-xs text-muted-foreground">Last · first donation</p>
            <p className="mt-1 text-sm">
              <span className="font-semibold">{lastDonation ? formatDate(lastDonation.donationDate) : "—"}</span>
              {firstDonation && <span className="block text-xs text-muted-foreground">First {formatDate(firstDonation.donationDate)}</span>}
            </p>
          </div>
        </CardContent>
      </Card>

      <div className="grid grid-cols-[minmax(0,1fr)] gap-4 lg:grid-cols-3 items-start">
        <div className="space-y-4">
          <Card>
            <CardHeader><CardTitle className="text-base">Profile</CardTitle></CardHeader>
            <CardContent className="grid gap-4 grid-cols-2">
              <DetailField
                label="IC / Passport"
                value={donor.icPassport ? (
                  <>
                    <span className="font-mono">{showId ? formatId(donor.icPassport) : maskId(donor.icPassport)}</span>
                    <button className="ml-2 text-xs font-normal text-muted-foreground underline" onClick={() => {
                      // Seeing a full IC number is logged: who looked at whose, and when.
                      if (!showId) void recordActivity({ action: "donor.view_id", targetType: "donor", targetId: donor.id, targetLabel: `${donor.bloodNo} · ${donor.fullName}` });
                      setShowId((v) => !v);
                    }}>
                      {showId ? "Hide" : "Show"}
                    </button>
                  </>
                ) : "—"}
              />
              <DetailField label="Age" value={`${age ?? "—"}${donor.dateOfBirth ? ` (DOB ${formatDate(donor.dateOfBirth)})` : ""}`} />
              <DetailField label="Weight" value={donor.weightKg !== null ? `${donor.weightKg} kg` : "—"} />
              <DetailField
                label="Privacy Consent"
                value={!donor.privacyConsentVersion
                  ? "Not yet agreed"
                  : `${donor.privacyConsentVersion === CURRENT_PRIVACY_NOTICE ? "Agreed" : "Agreed to an older notice"}${donor.privacyConsentAt ? ` ${formatDate(donor.privacyConsentAt)}` : ""}`}
              />
              <DetailField
                label="Mobile"
                value={donor.mobile ? (
                  <span className="flex flex-wrap items-center gap-x-3 gap-y-1">
                    {donor.mobile}
                    {phone && (
                      <>
                        <a href={phone.tel} className="inline-flex items-center gap-1 text-xs font-normal text-muted-foreground underline hover:text-foreground"><Phone className="h-3 w-3" aria-hidden />Call</a>
                        <a href={phone.whatsapp} target="_blank" rel="noreferrer" className="inline-flex items-center gap-1 text-xs font-normal text-muted-foreground underline hover:text-foreground"><MessageCircle className="h-3 w-3" aria-hidden />WhatsApp</a>
                      </>
                    )}
                  </span>
                ) : "—"}
              />
              <DetailField label="Race" value={donor.race || "—"} />
              <DetailField label="Location" value={[donor.city, donor.state].filter(Boolean).join(", ") || "—"} className="col-span-2" />
            </CardContent>
          </Card>

          <Card>
            <CardHeader><CardTitle className="text-base">Changes by staff</CardTitle></CardHeader>
            <CardContent className="text-sm">
              {log.loading && <p className="text-muted-foreground">Loading…</p>}
              {log.error && <p className="text-muted-foreground">Could not load the change history.</p>}
              {!log.loading && !log.error && changes.length === 0 && <p className="text-muted-foreground">No staff changes to this donor yet.</p>}
              {changes.map((c) => (
                <div key={c.id} className="border-b py-2 last:border-0">
                  <p className="font-medium">
                    {AUDIT_ACTION_LABELS[c.action as AuditAction] ?? c.action}
                    {c.before?.bloodType !== undefined && c.after?.bloodType !== undefined && c.before.bloodType !== c.after.bloodType
                      ? ` · ${String(c.before.bloodType)} → ${String(c.after.bloodType)}` : ""}
                  </p>
                  <p className="text-xs text-muted-foreground">
                    {c.at ? formatDateTime(c.at) : "Just now"} · {adminNames.get(c.actorId) ?? "An admin"}{c.reason ? ` · ${c.reason}` : ""}
                  </p>
                </div>
              ))}
            </CardContent>
          </Card>
        </div>

        <Card className="lg:col-span-2">
          <CardHeader><CardTitle className="text-base">Donation History</CardTitle></CardHeader>
          <CardContent>
            {records.loading && <p className="text-sm text-muted-foreground">Loading…</p>}
            {records.error && <p className="text-sm text-destructive">Could not load donations: {friendlyError(records.error)}</p>}
            {!records.loading && !records.error && history.length === 0 && (
              <p className="text-sm text-muted-foreground">No donations recorded yet.</p>
            )}
            {history.map((d) => (
              <button
                key={d.id}
                type="button"
                onClick={() => setSelectedId(d.id)}
                className={`flex w-full items-center justify-between py-2 border-b last:border-0 text-left text-sm hover:bg-secondary/50 ${d.status === "cancelled" ? "text-muted-foreground line-through" : ""}`}
              >
                <div>
                  <p className="font-medium">{d.eventName}{d.status === "cancelled" ? " (cancelled)" : ""}</p>
                  <p className="text-muted-foreground">{formatDate(d.donationDate)} · {d.location}</p>
                </div>
                <p className="font-medium">{d.bloodType} · {d.volumeMl} ml</p>
              </button>
            ))}
          </CardContent>
        </Card>

        {deferrals.length > 0 && (
          <Card className="lg:col-span-2 lg:col-start-2">
            <CardHeader><CardTitle className="text-base">Deferrals</CardTitle></CardHeader>
            <CardContent>
              {deferrals.map((d) => (
                <div
                  key={d.id}
                  className={`flex items-center justify-between py-2 border-b last:border-0 text-sm ${d.status === "cancelled" ? "text-muted-foreground line-through" : ""}`}
                >
                  <div>
                    <p className="font-medium">{d.reason}{d.status === "cancelled" ? " (cancelled)" : ""}</p>
                    <p className="text-muted-foreground">
                      {d.createdAt ? `Recorded ${formatDate(d.createdAt)}` : "Recorded"}{d.notes ? ` · ${d.notes}` : ""}
                    </p>
                    {deferralApplies(d) && !canCancelDeferral(d, me) && (
                      <p className="text-xs text-muted-foreground">{CANCEL_DEFERRAL_HINT}</p>
                    )}
                  </div>
                  <div className="flex items-center gap-3">
                    <p className="font-medium">{d.deferredUntil ? `Until ${formatDate(d.deferredUntil)}` : "Permanent"}</p>
                    {deferralApplies(d) && canCancelDeferral(d, me) && (
                      <button className="text-xs text-destructive underline" onClick={() => setCancelling(d)}>
                        Cancel
                      </button>
                    )}
                  </div>
                </div>
              ))}
            </CardContent>
          </Card>
        )}
      </div>

      {selected && (
        <DonationDetailDialog
          key={selected.id}
          record={selected}
          recordedByName={adminNames.get(selected.recordedBy) ?? selected.recordedBy}
          adminNames={adminNames}
          adminId={me.id}
          canEdit={canEditDonation(selected, me.id, me.role === "super_admin")}
          appeal={appeal.data ? {
            label: `${appeal.data.bloodType} appeal · ${appeal.data.hospital}`,
            bloodType: appeal.data.bloodType,
            compatibleBloodTypes: appeal.data.compatibleBloodTypes,
          } : null}
          onClose={() => setSelectedId(null)}
        />
      )}

      {action === "lab" && (
        <ReasonDialog
          title={kind === "correct" ? "Correct the lab blood type" : "Enter the lab blood type"}
          description={kind === "correct"
            ? `${donor.fullName}'s blood type was confirmed as ${donor.bloodType}. Check the lab report by blood number ${donor.bloodNo}, not by name. The donor is told it was a correction.`
            : `Check the lab report by blood number ${donor.bloodNo}, not by name. The donor entered ${donor.bloodType || "no blood type"}; they are told the result.`}
          confirmLabel={kind === "correct" ? "Save correction" : "Save lab result"}
          reasonOptional={kind === "confirm"}
          reasonPlaceholder={kind === "correct" ? "e.g. Last result was entered for the wrong donor; should be B+" : "e.g. Lab report 12 Dec"}
          canConfirm={!!labType && (kind === "confirm" || labType !== donor.bloodType)}
          onConfirm={saveLab}
          onCancel={() => setAction(null)}
        >
          <label className="grid gap-1.5 text-sm font-medium">
            Lab blood type
            <select value={labType} onChange={(e) => setLabType(e.target.value)} className="h-9 rounded-lg border border-input bg-card px-3 text-sm font-normal">
              <option value="">Choose…</option>
              {BLOOD_TYPES.map((t) => <option key={t} value={t}>{t}</option>)}
            </select>
          </label>
          {labType && labType !== donor.bloodType && (
            <p className="rounded-md bg-wait/10 px-3 py-2 text-sm">
              {donor.fullName} · {donor.bloodNo}: {donor.bloodType || "—"} → {labType}. Their donation records change too, and a donation for an appeal that cannot use {labType} stops counting towards it.
            </p>
          )}
        </ReasonDialog>
      )}
      {action === "undo" && (
        <ReasonDialog
          title="Undo the lab confirmation?"
          description={`For a confirmation made in error. The profile goes back to the blood type ${donor.fullName} entered (${donor.selfReportedBloodType ?? donor.bloodType}) until the lab result is entered again. The donor is told.`}
          confirmLabel="Undo confirmation"
          reasonPlaceholder="e.g. Confirmed against the wrong lab report"
          destructive
          onConfirm={undoLab}
          onCancel={() => setAction(null)}
        />
      )}
      {(action === "deactivate" || action === "reactivate") && (
        <ReasonDialog
          title={action === "deactivate" ? `Deactivate ${donor.fullName}'s account?` : `Reactivate ${donor.fullName}'s account?`}
          description={action === "deactivate"
            ? "For a duplicate account, the donor's own request, or someone who can never donate. They get no more event or appeal notices; their donation records are kept. The donor is told why."
            : "They will get event and appeal notices again. The donor is told."}
          confirmLabel={action === "deactivate" ? "Deactivate" : "Reactivate"}
          reasonPlaceholder={action === "deactivate" ? "e.g. Duplicate of BD-1A2B3C" : "e.g. Deactivated by mistake"}
          destructive={action === "deactivate"}
          onConfirm={changeActive}
          onCancel={() => setAction(null)}
        />
      )}

      <ConfirmDialog
        open={cancelling !== null}
        title="Cancel this deferral?"
        description={`Only if it was entered by mistake. ${donor.fullName} can then book and donate again, unless a recent donation or another deferral still applies.`}
        confirmLabel="Cancel deferral"
        cancelLabel="Keep"
        destructive
        onConfirm={confirmCancelDeferral}
        onCancel={() => setCancelling(null)}
      />
    </div>
  );
}

/** Reads the id from ?id= (see the route's page.tsx for why). */
export function DonorDetailClientFromUrl() {
  return <DonorDetailClient id={useSearchParams().get("id")} />;
}
