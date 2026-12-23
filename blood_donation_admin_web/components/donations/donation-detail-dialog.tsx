"use client";
import { useMemo, useState } from "react";
import Link from "next/link";
import { collection, orderBy, query } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import {
  cancelDonation, changeSummary, recordChangeFromDoc, updateDonation, type DonationRecord, type DonationType, DONATION_STATUS_LABELS,
} from "@/lib/data/donations";
import { BLOOD_TYPES } from "@/lib/utils/blood-type-colors";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { cn } from "@/lib/utils/cn";
import { ErrorSummary, FieldError, focusFirstError, invalidClass, type FieldErrors } from "@/components/ui/form-errors";
import { Label } from "@/components/ui/label";
import { DonorReportPanel } from "@/components/donations/donor-report-panel";
import { formatDate, formatDateTime } from "@/lib/utils/format";
import { friendlyError } from "@/lib/utils/errors";

const selectClass = "flex h-9 w-full rounded-md border border-input bg-transparent px-3 py-1 text-sm shadow-sm";
const textareaClass = "flex w-full rounded-md border border-input bg-transparent px-3 py-2 text-sm shadow-sm";
const ACTION_LABELS = { created: "Recorded", edited: "Edited", cancelled: "Cancelled" } as const;

/** The appeal a donation counts towards, as the dialog shows it. */
export interface DonationAppeal {
  label: string;
  bloodType: string;
  compatibleBloodTypes: string[];
}

/**
 * A donation record's details and its change history, with an edit mode for
 * the admin allowed to correct it. A donation counted towards `appeal` may only
 * be corrected to a blood type that appeal can use. The same admin may cancel
 * a record entered by mistake; it stays on file and never counts again. Both
 * need a reason, which goes into the history as in the admin app.
 */
export function DonationDetailDialog({ record, number, recordedByName, adminNames, adminId, canEdit, appeal, onClose }: {
  record: DonationRecord;
  /** DON-2026-0123. */
  number?: string;
  recordedByName: string;
  /** Admin id to name, for the history. */
  adminNames: Map<string, string>;
  /** The signed-in admin, who is named in the history for an edit or cancellation. */
  adminId: string;
  canEdit: boolean;
  appeal?: DonationAppeal | null;
  onClose: () => void;
}) {
  const bloodTypeChoices = appeal ? BLOOD_TYPES.filter((t) => appeal.compatibleBloodTypes.includes(t)) : BLOOD_TYPES;
  const [mode, setMode] = useState<"view" | "edit" | "cancel">("view");
  const [bloodType, setBloodType] = useState(record.bloodType);
  const [volume, setVolume] = useState(String(record.volumeMl));
  const [donationType, setDonationType] = useState<DonationType>(record.donationType);
  const [notes, setNotes] = useState(record.notes ?? "");
  const [reason, setReason] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [fieldErrors, setFieldErrors] = useState<FieldErrors>({});
  const clearError = (key: string) => setFieldErrors((e) => { if (!e[key]) return e; const next = { ...e }; delete next[key]; return next; });
  const [saving, setSaving] = useState(false);

  const historyQuery = useMemo(
    () => query(collection(firestore, "donationRecords", record.id, "history"), orderBy("at", "desc")),
    [record.id],
  );
  const history = useFirestoreQuery(historyQuery, (d) => recordChangeFromDoc(d.id, d.data()));

  function switchTo(next: typeof mode) {
    setMode(next);
    setReason("");
    setError(null);
    setFieldErrors({});
  }

  /** Checks every field at once; false when something needs changing. */
  function check(found: FieldErrors): boolean {
    setFieldErrors(found);
    setError(null);
    if (Object.keys(found).length === 0) return true;
    focusFirstError(found, ["volume", "reason"], { volume: "edit-volume", reason: "change-reason" });
    return false;
  }

  async function run(action: () => Promise<void>, fallback: string, found: FieldErrors = {}) {
    if (!reason.trim()) found = { ...found, reason: mode === "cancel" ? "Say why the record is being cancelled." : "Say why the record is being changed." };
    if (!check(found)) return;
    setSaving(true);
    try {
      await action();
      onClose();
    } catch (err) {
      setError(friendlyError(err, fallback));
      setSaving(false);
    }
  }

  function save() {
    const volumeMl = Number(volume);
    const found: FieldErrors = Number.isInteger(volumeMl) && volumeMl > 0 ? {} : { volume: "Enter the volume as a whole number of millilitres, e.g. 450." };
    return run(
      () => updateDonation(record, { bloodType, volumeMl, donationType, notes: notes.trim() || null }, { reason, adminId }),
      "Could not save the record.",
      found,
    );
  }

  const lockedReason = canEdit ? undefined : record.status === "cancelled"
    ? "A cancelled record cannot be changed"
    : "Only the recording admin or a super admin can change it";

  const reasonField = (label: string, placeholder: string) => (
    <div className="space-y-1">
      <Label htmlFor="change-reason">{label}</Label>
      <textarea
        id="change-reason"
        rows={2}
        aria-invalid={!!fieldErrors.reason}
        className={cn(textareaClass, invalidClass(fieldErrors.reason))}
        placeholder={placeholder}
        value={reason}
        onChange={(e) => { setReason(e.target.value); clearError("reason"); }}
      />
      <FieldError message={fieldErrors.reason} />
    </div>
  );

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4" onClick={onClose}>
      <div
        className="w-full max-w-lg max-h-[90vh] overflow-y-auto rounded-xl border bg-card p-6 shadow-lg"
        onClick={(e) => e.stopPropagation()}
      >
        <h2 className="text-lg font-semibold">{record.donorName}</h2>
        <p className="text-sm text-muted-foreground">{[number, record.bloodNo].filter(Boolean).join(" · ")}</p>
        <ErrorSummary errors={fieldErrors} className="mt-4" />
        {mode === "edit" && (
          <div className="mt-4 space-y-3 text-sm">
            <div className="space-y-1">
              <Label htmlFor="edit-blood-type">Blood Type</Label>
              <select id="edit-blood-type" className={selectClass} value={bloodType} onChange={(e) => setBloodType(e.target.value)}>
                {bloodTypeChoices.map((t) => <option key={t} value={t}>{t}</option>)}
              </select>
              {appeal && (
                <p className="text-xs text-muted-foreground">
                  Counts towards the {appeal.bloodType} appeal, so only {appeal.compatibleBloodTypes.join(", ")} can be chosen.
                </p>
              )}
            </div>
            <div className="space-y-1">
              <Label htmlFor="edit-volume">Volume (ml)</Label>
              <Input id="edit-volume" type="number" min={1} aria-invalid={!!fieldErrors.volume} className={invalidClass(fieldErrors.volume)} value={volume} onChange={(e) => { setVolume(e.target.value); clearError("volume"); }} />
              <FieldError message={fieldErrors.volume} />
            </div>
            <div className="space-y-1">
              <Label htmlFor="edit-type">Donation Type</Label>
              <select id="edit-type" className={selectClass} value={donationType} onChange={(e) => setDonationType(e.target.value as DonationType)}>
                <option value="whole_blood">Whole blood</option>
                <option value="component">Component</option>
              </select>
            </div>
            <div className="space-y-1">
              <Label htmlFor="edit-notes">Notes</Label>
              <textarea id="edit-notes" rows={3} className={textareaClass} value={notes} onChange={(e) => setNotes(e.target.value)} />
            </div>
            {reasonField("Reason for the change", "e.g. Blood type confirmed by the lab")}
            <p className="text-xs text-muted-foreground">
              A change to the blood type, volume or donation type is sent to the donor with your reason; notes are for staff only and are not sent. The next eligible date is recalculated, and every change is kept in the record&apos;s history.
            </p>
          </div>
        )}
        {mode === "cancel" && (
          <div className="mt-4 space-y-3 text-sm">
            <p>
              Only cancel a record entered by mistake. It will no longer count as a donation
              {record.appealId ? ", its appeal gets the unit back," : ""} and {record.bloodNo === "—" ? "the donor" : record.donorName} is told. This cannot be undone.
            </p>
            {reasonField("Reason for cancelling", "e.g. Recorded for the wrong donor")}
          </div>
        )}
        {mode === "view" && (
          <>
            <DonorReportPanel record={record} adminId={adminId} canEdit={canEdit} />
            <dl className="mt-4 space-y-2 text-sm">
              <div className="flex justify-between"><dt className="text-muted-foreground">Blood Type</dt><dd>{record.bloodType}</dd></div>
              <div className="flex justify-between"><dt className="text-muted-foreground">Volume</dt><dd>{record.volumeMl} ml</dd></div>
              <div className="flex justify-between"><dt className="text-muted-foreground">Donation Type</dt><dd className="capitalize">{record.donationType.replace("_", " ")}</dd></div>
              {record.bagNo && <div className="flex justify-between"><dt className="text-muted-foreground">Bag No.</dt><dd className="tabular-nums">{record.bagNo}</dd></div>}
              {(record.weightKg != null || record.haemoglobin != null || record.bloodPressure) && (
                <div className="flex justify-between">
                  <dt className="text-muted-foreground">Checked on site</dt>
                  <dd className="text-right">
                    {[
                      record.weightKg != null && `${record.weightKg} kg`,
                      record.haemoglobin != null && `Hb ${record.haemoglobin} g/dL`,
                      record.bloodPressure && `${record.bloodPressure} mmHg`,
                    ].filter(Boolean).join(" · ")}
                  </dd>
                </div>
              )}
              <div className="flex justify-between"><dt className="text-muted-foreground">Date</dt><dd>{formatDate(record.donationDate)}</dd></div>
              <div className="flex justify-between">
                <dt className="text-muted-foreground">{record.appealId ? "Blood Bank" : "Event"}</dt>
                <dd className="text-right">{record.eventName}</dd>
              </div>
              {record.appealId && (
                <div className="flex justify-between">
                  <dt className="text-muted-foreground">Appeal</dt>
                  <dd className="text-right">
                    <Link className="underline" href={`/emergency/view?id=${record.appealId}`}>{appeal?.label ?? "View appeal"}</Link>
                  </dd>
                </div>
              )}
              <div className="flex justify-between"><dt className="text-muted-foreground">Location</dt><dd className="text-right">{record.location}</dd></div>
              <div className="flex justify-between"><dt className="text-muted-foreground">Recorded By</dt><dd>{recordedByName}</dd></div>
              <div className="flex justify-between"><dt className="text-muted-foreground">Status</dt><dd>{DONATION_STATUS_LABELS[record.status]}</dd></div>
              {record.cancelReason && (
                <div><dt className="text-muted-foreground">Why it was cancelled</dt><dd className="mt-1">{record.cancelReason}</dd></div>
              )}
              {record.notes && (
                <div><dt className="text-muted-foreground">Notes</dt><dd className="mt-1">{record.notes}</dd></div>
              )}
            </dl>
            {record.eligibilityIssue && (
              <div className="mt-3 rounded-md border border-amber-500/40 bg-amber-500/5 px-3 py-2 text-sm">
                <p className="font-medium text-amber-700 dark:text-amber-400">Recorded despite an eligibility warning</p>
                <p className="mt-1">{record.eligibilityIssue}</p>
                {record.overrideReason && <p className="mt-1 text-muted-foreground">Why: {record.overrideReason}</p>}
              </div>
            )}
            <div className="mt-4 text-sm">
              <p className="font-medium">History</p>
              {history.loading && <p className="text-muted-foreground">Loading…</p>}
              {history.error && <p className="text-destructive">Could not load the history: {friendlyError(history.error)}</p>}
              {!history.loading && !history.error && history.data.length === 0 && (
                <p className="text-muted-foreground">No history kept for this record.</p>
              )}
              <ol className="mt-1 space-y-2">
                {history.data.map((h) => (
                  <li key={h.id} className="border-l-2 pl-3">
                    <p>
                      <span className="font-medium">{ACTION_LABELS[h.action]}</span>
                      <span className="text-muted-foreground"> · {adminNames.get(h.by) ?? h.by}{h.at ? ` · ${formatDateTime(h.at)}` : ""}</span>
                    </p>
                    {Object.keys(h.changes).length > 0 && <p>{changeSummary(h.changes)}</p>}
                    {h.reason && <p className="text-muted-foreground">{h.action === "created" ? "Override: " : "Reason: "}{h.reason}</p>}
                  </li>
                ))}
              </ol>
            </div>
          </>
        )}
        {error && <p className="mt-3 text-sm text-destructive" role="alert">{error}</p>}
        <div className="mt-6 flex justify-end gap-2">
          {mode === "edit" && (
            <>
              <Button variant="outline" onClick={() => switchTo("view")} disabled={saving}>Back</Button>
              <Button onClick={save} disabled={saving}>{saving ? "Saving…" : "Save"}</Button>
            </>
          )}
          {mode === "cancel" && (
            <>
              <Button variant="outline" onClick={() => switchTo("view")} disabled={saving}>Keep</Button>
              <Button
                variant="destructive"
                disabled={saving}
                onClick={() => run(() => cancelDonation(record, { reason, adminId }), "Could not cancel the record.")}
              >
                {saving ? "Cancelling…" : "Cancel record"}
              </Button>
            </>
          )}
          {mode === "view" && (
            <>
              {record.status !== "cancelled" && (
                <Button
                  variant="outline"
                  className="mr-auto text-destructive"
                  disabled={!canEdit}
                  title={lockedReason}
                  onClick={() => switchTo("cancel")}
                >
                  Cancel record
                </Button>
              )}
              <Button variant="outline" onClick={onClose}>Close</Button>
              <Button disabled={!canEdit} title={lockedReason} onClick={() => switchTo("edit")}>Edit</Button>
            </>
          )}
        </div>
      </div>
    </div>
  );
}
