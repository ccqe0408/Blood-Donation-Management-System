"use client";
import { useMemo, useState } from "react";
import { doc } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import { CONTACT_FIELDS, contactFromDoc, contactProblems, saveContact, type BloodBankContact } from "@/lib/data/blood-bank-contact";
import { friendlyError } from "@/lib/utils/errors";
import { Button } from "@/components/ui/button";
import { Card } from "@/components/ui/card";
import { FieldError, invalidClass } from "@/components/ui/form-errors";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";

const FIELDS: Record<keyof BloodBankContact, { label: string; placeholder: string; max: number }> = {
  phone: { label: "Phone", placeholder: "03-2613 2688", max: 30 },
  email: { label: "Email", placeholder: "info@hospital.gov.my", max: 100 },
  hoursEn: { label: "Office hours (English)", placeholder: "Mon to Fri, 8 am to 5 pm", max: 200 },
  hoursMs: { label: "Office hours (Malay)", placeholder: "Isnin hingga Jumaat, 8 pagi hingga 5 petang", max: 200 },
};

/** How donors reach the blood bank, as the donor app shows it. Super admins only. */
export function ContactSetting() {
  const ref = useMemo(() => doc(firestore, "settings", "contact"), []);
  const stored = useFirestoreDoc(ref, (snap) => contactFromDoc(snap.data()));
  const saved = stored.data ?? contactFromDoc(null);
  const [edits, setEdits] = useState<Partial<BloodBankContact>>({});
  const [checked, setChecked] = useState(false);
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const shown = { ...saved, ...edits };
  const changed = CONTACT_FIELDS.some((k) => shown[k].trim() !== saved[k]);
  const problems = checked ? contactProblems(shown) : {};

  async function save() {
    setMessage(null);
    setError(null);
    setChecked(true);
    if (Object.keys(contactProblems(shown)).length > 0) return;
    setBusy(true);
    try {
      await saveContact(shown, saved);
      setEdits({});
      setChecked(false);
      setMessage("Saved. Donors see it in the app now.");
    } catch (err) {
      setError(friendlyError(err, "Could not save the contact details."));
    } finally {
      setBusy(false);
    }
  }

  return (
    <Card className="overflow-hidden">
      <div className="px-6 py-5">
        <h2 className="text-base font-semibold">Blood bank contact details</h2>
        <p className="text-sm text-muted-foreground">Shown to donors on the app&apos;s Help page and in the privacy notice. Anything left empty is not shown.</p>
      </div>
      <form className="space-y-4 border-t px-6 py-4" noValidate onSubmit={(e) => { e.preventDefault(); void save(); }}>
        <div className="grid gap-4 md:grid-cols-2">
          {CONTACT_FIELDS.map((k) => (
            <div key={k} className="space-y-1">
              <Label htmlFor={`contact-${k}`}>{FIELDS[k].label}</Label>
              <Input
                id={`contact-${k}`}
                type={k === "phone" ? "tel" : k === "email" ? "email" : "text"}
                value={shown[k]}
                maxLength={FIELDS[k].max}
                placeholder={FIELDS[k].placeholder}
                disabled={stored.loading || !!stored.error}
                aria-invalid={!!problems[k]}
                className={invalidClass(problems[k])}
                onChange={(e) => { const value = e.target.value; setMessage(null); setEdits((s) => ({ ...s, [k]: value })); }}
              />
              <FieldError message={problems[k]} />
            </div>
          ))}
        </div>
        <div className="flex flex-wrap items-center gap-3">
          <Button type="submit" disabled={busy || stored.loading || !!stored.error || !changed}>{busy ? "Saving…" : "Save"}</Button>
          {message && <p className="text-sm text-ok" role="status">{message}</p>}
          {(error || stored.error) && (
            <p className="text-sm text-destructive" role="alert">{error ?? `Could not load the contact details: ${friendlyError(stored.error)}`}</p>
          )}
        </div>
      </form>
    </Card>
  );
}
