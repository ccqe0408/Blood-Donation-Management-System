"use client";
import { useMemo, useState } from "react";
import { doc } from "firebase/firestore";
import { Flag } from "lucide-react";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import {
  advanceReport, correctedSince, isOverdue, reportFromDoc, REPORT_OUTCOME_LABELS, REPORT_STATUS_LABELS,
  type DonationReport, type ReportLine, type ReportOutcome, type ReportStep,
} from "@/lib/data/donation-reports";
import type { DonationRecord } from "@/lib/data/donations";
import { dateKey } from "@/lib/dashboard/date-ranges";
import { Button } from "@/components/ui/button";
import { formatDate, formatDateTime } from "@/lib/utils/format";
import { friendlyError } from "@/lib/utils/errors";
import { cn } from "@/lib/utils/cn";

const fieldClass = "w-full rounded-md border border-input bg-card px-3 py-2 text-sm font-normal";

/** What the donor reported about this record, what was answered, and the next step. Nothing when there is no report. */
export function DonorReportPanel({ record, adminId, canEdit }: {
  record: DonationRecord;
  adminId: string;
  /** Whether this admin may correct the record themselves. */
  canEdit: boolean;
}) {
  const ref = useMemo(() => doc(firestore, "donationReports", record.id), [record.id]);
  const { data: report, error } = useFirestoreDoc(ref, (snap) => reportFromDoc(snap.id, snap.data() ?? {}));
  if (error) return <p className="mt-4 text-sm text-destructive">Could not load the donor&apos;s reports: {friendlyError(error)}</p>;
  if (!report) return null;
  return <ReportCard report={report} record={record} adminId={adminId} canEdit={canEdit} />;
}

function lineTitle(l: ReportLine): string {
  switch (l.kind) {
    case "submitted": return "Donor";
    case "processing": return "Started";
    case "more_time": return "More time needed";
    case "resolved": return l.outcome ? `Answered: ${REPORT_OUTCOME_LABELS[l.outcome]}` : "Answered";
  }
}

function ReportCard({ report, record, adminId, canEdit }: {
  report: DonationReport;
  record: DonationRecord;
  adminId: string;
  canEdit: boolean;
}) {
  const [form, setForm] = useState<"more_time" | "resolved" | null>(null);
  const [text, setText] = useState("");
  const [day, setDay] = useState("");
  const [outcome, setOutcome] = useState<ReportOutcome | "">("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [tomorrow] = useState(() => dateKey(new Date(Date.now() + 86_400_000)));
  const open = report.status !== "resolved";
  const overdue = isOverdue(report);
  const corrected = correctedSince(record, report);

  function show(next: typeof form) {
    setForm(next);
    setText("");
    setDay("");
    setOutcome("");
    setError(null);
  }

  async function run(step: ReportStep) {
    setBusy(true);
    setError(null);
    try {
      await advanceReport(record, step, adminId);
      show(null);
    } catch (err) {
      setError(friendlyError(err, "Could not save."));
    } finally {
      setBusy(false);
    }
  }

  return (
    <section
      aria-label="Donor's report"
      className={cn(
        "mt-4 rounded-lg border px-3 py-3 text-sm",
        overdue ? "border-crimson/40 bg-crimson-soft/50" : open ? "border-[#EBCB9F] bg-[#FFF7EC]" : "bg-background",
      )}
    >
      <div className="flex flex-wrap items-center justify-between gap-2">
        <p className="flex items-center gap-2 font-medium"><Flag className="h-4 w-4" aria-hidden />The donor reported a problem</p>
        <span className={cn("text-xs font-medium", overdue ? "text-crimson" : "text-muted-foreground")}>
          {REPORT_STATUS_LABELS[report.status]}
          {open && report.dueAt && ` · ${overdue ? "reply was due" : "reply by"} ${formatDate(report.dueAt)}`}
        </span>
      </div>
      <ol className="mt-2 space-y-2">
        {report.log.map((l, i) => (
          <li key={i} className="border-l-2 pl-3">
            <p className="text-xs text-muted-foreground">
              {lineTitle(l)}
              {l.at && ` · ${formatDateTime(l.at)}`}
              {l.dueAt && ` · new reply date ${formatDate(l.dueAt)}`}
            </p>
            {l.text && <p className="whitespace-pre-wrap break-words">{l.text}</p>}
          </li>
        ))}
      </ol>

      {open && form === null && (
        <div className="mt-3 flex flex-wrap gap-2">
          <Button size="sm" onClick={() => show("resolved")} disabled={busy}>Reply to donor</Button>
          <Button size="sm" variant="outline" onClick={() => show("more_time")} disabled={busy}>Need more time</Button>
          {report.status === "submitted" && (
            <Button size="sm" variant="outline" onClick={() => run({ kind: "processing" })} disabled={busy}>Start on it</Button>
          )}
        </div>
      )}

      {open && form === "more_time" && (
        <div className="mt-3 space-y-3">
          <label className="grid gap-1 font-medium">
            New reply date
            <input type="date" min={tomorrow} value={day} onChange={(e) => setDay(e.target.value)} className={cn(fieldClass, "max-w-[12rem]")} />
          </label>
          <label className="grid gap-1 font-medium">
            Why it needs more time (sent to the donor)
            <textarea rows={2} value={text} onChange={(e) => setText(e.target.value)} placeholder="e.g. The lab is checking your blood type again" className={fieldClass} />
          </label>
          <div className="flex gap-2">
            <Button size="sm" disabled={busy || !day || day < tomorrow || !text.trim()} onClick={() => run({ kind: "more_time", reason: text, day })}>
              {busy ? "Saving…" : "Save and tell the donor"}
            </Button>
            <Button size="sm" variant="outline" onClick={() => show(null)} disabled={busy}>Back</Button>
          </div>
        </div>
      )}

      {open && form === "resolved" && (
        <div className="mt-3 space-y-3">
          <fieldset className="space-y-1.5">
            <legend className="font-medium">What did you find?</legend>
            <label className={cn("flex items-start gap-2", !corrected && "text-muted-foreground")}>
              <input type="radio" name="report-outcome" className="mt-1" checked={outcome === "corrected"} disabled={!corrected} onChange={() => setOutcome("corrected")} />
              <span>
                {REPORT_OUTCOME_LABELS.corrected}
                {!corrected && (
                  <span className="block text-xs">
                    The record has not changed since the report.{" "}
                    {canEdit ? "Edit or cancel it below first." : "Ask whoever recorded it, or a super admin, to edit or cancel it first."}
                  </span>
                )}
              </span>
            </label>
            <label className="flex items-start gap-2">
              <input type="radio" name="report-outcome" className="mt-1" checked={outcome === "confirmed"} onChange={() => setOutcome("confirmed")} />
              <span>{REPORT_OUTCOME_LABELS.confirmed}</span>
            </label>
          </fieldset>
          <label className="grid gap-1 font-medium">
            Reply to the donor
            <textarea rows={3} value={text} onChange={(e) => setText(e.target.value)} placeholder="e.g. The bag label shows 450 ml, so the volume is right." className={fieldClass} />
          </label>
          <div className="flex gap-2">
            <Button size="sm" disabled={busy || !outcome || !text.trim()} onClick={() => outcome && run({ kind: "resolved", outcome, reply: text })}>
              {busy ? "Sending…" : "Send reply and close"}
            </Button>
            <Button size="sm" variant="outline" onClick={() => show(null)} disabled={busy}>Back</Button>
          </div>
        </div>
      )}
      {error && <p className="mt-2 text-destructive" role="alert">{error}</p>}
    </section>
  );
}
