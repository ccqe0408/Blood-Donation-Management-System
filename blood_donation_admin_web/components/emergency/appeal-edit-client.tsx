"use client";
import { useMemo, useState } from "react";
import dynamic from "next/dynamic";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { doc } from "firebase/firestore";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { PageHeader } from "@/components/ui/page-header";
import { SendConfirmDialog } from "@/components/ui/send-confirm-dialog";
import { TitleCaseInput } from "@/components/ui/title-case-input";
import { ErrorSummary, FieldError, focusFirstError, invalidClass, type FieldErrors } from "@/components/ui/form-errors";
import { AddressFields } from "@/components/ui/address-fields";
import { addressFieldErrors, formatAddress, sameAddress, storedAddressValues, type AddressParts } from "@/lib/utils/address";

const ADDRESS_ERROR = { details: "addressDetails", state: "state", city: "city", postcode: "postcode" } as const;
const ADDRESS_IDS = { addressDetails: "address-details", state: "address-state", city: "address-city", postcode: "address-postcode" };
import { AppealTypePicker, BankContactFields, NotesField, UrgencyPicker } from "@/components/emergency/appeal-form-parts";
import { useRequireAdmin } from "@/lib/auth/session";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import { appealFromDoc, bankContactErrors, bankContactOf, parseUnits, tidyBankContact, type AppealRecord } from "@/lib/data/appeals";
import {
  describeChanges, editError, editInputOf, editMode, planEditNotices, updateAppeal,
  type AppealEditInput, type PledgerNotice,
} from "@/lib/data/appeal-changes";
import { useUnsavedChangesWarning } from "@/lib/hooks/use-unsaved-changes-warning";
import { friendlyError } from "@/lib/utils/errors";
import { sameName, tidySpaces } from "@/lib/utils/text";
import { useCrumb } from "@/components/nav/breadcrumb";

const EventMap = dynamic(() => import("@/components/events/event-map").then((m) => m.EventMap), { ssr: false });

/** An ISO time as a datetime-local value in this computer's time. */
function toLocalInput(iso: string): string {
  const d = new Date(iso);
  d.setMinutes(d.getMinutes() - d.getTimezoneOffset());
  return d.toISOString().slice(0, 16);
}

export function AppealEditClient({ id }: { id: string | null }) {
  const ref = useMemo(() => (id ? doc(firestore, "emergencyAppeals", id) : null), [id]);
  const { data: appeal, loading, error } = useFirestoreDoc(ref, (snap) => appealFromDoc(snap.id, snap.data()!));

  useCrumb(appeal ? `Edit · ${appeal.bloodType} · ${appeal.hospital}` : null);

  if (loading) return <div className="p-8 text-muted-foreground">Loading…</div>;
  if (error) return <div className="p-8 text-destructive">Could not load the appeal: {friendlyError(error)}</div>;
  if (!appeal) return <div className="p-8 text-muted-foreground">Appeal not found</div>;
  if (editMode(appeal) === "none") {
    return (
      <div className="p-8 space-y-2">
        <p className="text-muted-foreground">This appeal is closed, so it can no longer be edited.</p>
        <Link className="text-sm underline" href={`/emergency/view?id=${appeal.id}`}>Back to the appeal</Link>
      </div>
    );
  }
  return <AppealEditForm original={appeal} />;
}

/** Everything wrong with the edit at once, by field. */
export function editFieldErrors(
  original: AppealRecord,
  input: AppealEditInput,
  now: Date = new Date(),
  /** The address parts, when the admin changed the address. */
  address?: AddressParts,
): FieldErrors {
  const errors: FieldErrors = {};
  const units = input.unitsNeeded;
  if (!Number.isInteger(units) || units < 1 || units > 500) errors.units = "Enter a whole number of units from 1 to 500.";
  else if (units < original.unitsCollected) errors.units = `${original.unitsCollected} units have been donated, so it cannot be less than ${original.unitsCollected}.`;
  else if (editMode(original, now) === "units" && units <= original.unitsCollected) {
    errors.units = "This appeal is fulfilled. To reopen it, ask for more units than have been donated.";
  }
  if (editMode(original, now) === "units") return errors;
  if (!input.expiredAt) errors.deadline = "Enter the deadline.";
  else if (input.expiredAt !== original.expiredAt && new Date(input.expiredAt) <= now) errors.deadline = "The new deadline must be in the future.";
  if (!input.hospital.trim()) errors.hospital = "Enter the blood bank or hospital.";
  if (address) Object.assign(errors, addressFieldErrors(address));
  else if (!input.hospitalAddress.trim()) errors.addressDetails = "Enter the address.";
  Object.assign(errors, bankContactErrors(bankContactOf(input)));
  return errors;
}

function AppealEditForm({ original }: { original: AppealRecord }) {
  const router = useRouter();
  const admin = useRequireAdmin();
  const unitsOnly = editMode(original) === "units";
  const [values, setValues] = useState(() => ({ ...editInputOf(original), units: String(original.unitsNeeded), deadline: toLocalInput(original.expiredAt) }));
  const [stored] = useState(() => storedAddressValues(original.hospitalAddress, original));
  const [address, setAddress] = useState<AddressParts>(stored.address);
  const addressChanged = !sameAddress(address, stored.storedAddress.parts);

  /** A changed address is saved in the standard form; an untouched one exactly as stored. */
  function changeAddress(next: AddressParts, changed: (keyof AddressParts)[]) {
    setAddress(next);
    const same = sameAddress(next, stored.storedAddress.parts);
    set({ hospitalAddress: same ? original.hospitalAddress : formatAddress(next) });
    setFieldErrors((e) => {
      const keys = changed.map((k) => ADDRESS_ERROR[k]);
      if (!keys.some((k) => e[k])) return e;
      const out = { ...e };
      for (const k of keys) delete out[k];
      return out;
    });
  }
  const [error, setError] = useState<string | null>(null);
  const [fieldErrors, setFieldErrors] = useState<FieldErrors>({});
  const [busy, setBusy] = useState(false);
  const [saved, setSaved] = useState(false);
  const [pending, setPending] = useState<{ input: AppealEditInput; notices: PledgerNotice[] } | null>(null);
  const set = (change: Partial<typeof values>) => {
    setValues((v) => ({ ...v, ...change }));
    const keys = Object.keys(change).map((k) => (k === "hospitalAddress" ? "address" : k));
    if ("hoursMs" in change) keys.push("hoursEn");
    setFieldErrors((e) => {
      if (!keys.some((k) => e[k])) return e;
      const next = { ...e };
      for (const k of keys) delete next[k];
      return next;
    });
  };

  const contact = bankContactOf(values);
  // A moved appeal would otherwise keep the old blood bank's phone and hours unnoticed.
  const contactStale = !sameName(values.hospital, original.hospital) && Object.values(contact).some(Boolean)
    && JSON.stringify(contact) === JSON.stringify(bankContactOf(original));

  function inputOf(): AppealEditInput | null {
    const units = parseUnits(values.units);
    const deadline = new Date(values.deadline);
    const input: AppealEditInput = {
      appealType: values.appealType, urgency: values.urgency, unitsNeeded: units ?? NaN,
      // An unchanged deadline keeps its exact stored time.
      expiredAt: values.deadline === toLocalInput(original.expiredAt) ? original.expiredAt
        : Number.isNaN(deadline.getTime()) ? "" : deadline.toISOString(),
      hospital: tidySpaces(values.hospital), hospitalAddress: values.hospitalAddress,
      ...(addressChanged ? { state: address.state, city: address.city, postcode: address.postcode } : {}),
      location: values.location, description: values.description.trim(),
      ...tidyBankContact(contact),
    };
    const found = editFieldErrors(original, input, new Date(), addressChanged ? address : undefined);
    setFieldErrors(found);
    if (Object.keys(found).length > 0) {
      focusFirstError(found, ["units", "deadline", "hospital", "addressDetails", "state", "city", "postcode", "bankPhone", "hoursEn"], ADDRESS_IDS);
      return null;
    }
    const problem = editError(original, input);
    if (problem) {
      setError(problem);
      return null;
    }
    return input;
  }

  const dirty = describeChanges(original, { ...values, unitsNeeded: Number(values.units), expiredAt: values.deadline === toLocalInput(original.expiredAt) ? original.expiredAt : new Date(values.deadline).toISOString() }).length > 0;
  useUnsavedChangesWarning(!saved && dirty);

  async function save(input: AppealEditInput, notices: PledgerNotice[]) {
    setBusy(true);
    try {
      const { notified } = await updateAppeal(original, input, notices, admin.id);
      setSaved(true);
      router.push(`/emergency/view?id=${original.id}&notice=${notified ? "edited" : "edited-not-notified"}`);
    } catch (err) {
      setPending(null);
      setError(friendlyError(err, "Could not save the appeal."));
      setBusy(false);
    }
  }

  async function onSubmit(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    const input = inputOf();
    if (!input) return;
    if (describeChanges(original, input).length === 0) {
      router.push(`/emergency/view?id=${original.id}`);
      return;
    }
    setBusy(true);
    try {
      const notices = await planEditNotices(original, input);
      if (notices.length > 0) {
        setPending({ input, notices });
        setBusy(false);
        return;
      }
    } catch (err) {
      setError(friendlyError(err, "Could not check who pledged."));
      setBusy(false);
      return;
    }
    await save(input, []);
  }

  const told = pending ? new Set(pending.notices.flatMap((n) => n.userIds)).size : 0;

  return (
    <div className="space-y-6 p-4 sm:p-6 lg:p-8">
      <PageHeader
        title={`Edit ${original.bloodType} appeal`}
        description={unitsOnly
          ? "This appeal is fulfilled. Ask for more units to reopen it; nothing else can change."
          : "Donors who pledged are told only if the place changes or the deadline moves before the day they planned."}
        back={{ href: `/emergency/view?id=${original.id}`, label: `${original.bloodType} appeal` }}
      />
      <form onSubmit={onSubmit} className="space-y-6" noValidate>
        <ErrorSummary errors={fieldErrors} />
        <div className="grid grid-cols-[minmax(0,1fr)] gap-6 lg:grid-cols-2 items-start">
          <Card>
            <CardContent className="p-6 space-y-5">
              <h2 className="font-semibold">What is needed</h2>
              <div className="space-y-1">
                <p className="text-sm font-medium">Blood type</p>
                <p className="text-sm"><span className="font-semibold">{original.bloodType}</span> <span className="text-xs text-muted-foreground">· cannot be changed; close this appeal and raise a new one instead.</span></p>
              </div>
              <div className="grid gap-4 sm:grid-cols-2">
                <div className="space-y-2">
                  <Label htmlFor="units">Units needed (donors)</Label>
                  <Input id="units" type="number" min={Math.max(1, original.unitsCollected)} max={500} aria-invalid={!!fieldErrors.units} className={invalidClass(fieldErrors.units)} value={values.units} onChange={(e) => set({ units: e.target.value })} />
                  <FieldError message={fieldErrors.units} />
                  <p className="text-xs text-muted-foreground">{original.unitsCollected} donated so far; it cannot go below that.</p>
                </div>
                <div className="space-y-2">
                  <Label htmlFor="deadline">Deadline</Label>
                  <Input id="deadline" type="datetime-local" disabled={unitsOnly} aria-invalid={!!fieldErrors.deadline} className={invalidClass(fieldErrors.deadline)} value={values.deadline} onChange={(e) => set({ deadline: e.target.value })} />
                  <FieldError message={fieldErrors.deadline} />
                </div>
              </div>
              <AppealTypePicker value={values.appealType} onChange={(appealType) => set({ appealType })} disabled={unitsOnly} />
              <UrgencyPicker value={values.urgency} onChange={(urgency) => set({ urgency })} disabled={unitsOnly} />
              <NotesField value={values.description} onChange={(description) => set({ description })} disabled={unitsOnly} />
            </CardContent>
          </Card>
          <Card>
            <CardContent className="p-6 space-y-4">
              <h2 className="font-semibold">Where to donate</h2>
              <div className="space-y-2">
                <Label htmlFor="hospital">Blood bank / hospital</Label>
                <TitleCaseInput id="hospital" disabled={unitsOnly} aria-invalid={!!fieldErrors.hospital} className={invalidClass(fieldErrors.hospital)} value={values.hospital} onValueChange={(hospital) => set({ hospital })} />
                <FieldError message={fieldErrors.hospital} />
              </div>
              <AddressFields
                id="address"
                disabled={unitsOnly}
                value={address}
                onChange={changeAddress}
                errors={{ details: fieldErrors.addressDetails, state: fieldErrors.state, city: fieldErrors.city, postcode: fieldErrors.postcode }}
              />
              <BankContactFields
                value={contact}
                errors={fieldErrors}
                disabled={unitsOnly}
                onChange={set}
                hint={contactStale ? `Check these: they are still the ones for ${original.hospital}.` : null}
              />
              <div className="space-y-2">
                <Label>{unitsOnly ? "Location" : "Click the map to move the pin"}</Label>
                <EventMap center={values.location} marker={values.location} onPick={unitsOnly ? undefined : (location) => set({ location })} />
              </div>
            </CardContent>
          </Card>
        </div>
        {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
        <div className="flex flex-col-reverse gap-2 sm:flex-row sm:justify-end">
          <Button asChild variant="outline"><Link href={`/emergency/view?id=${original.id}`}>Cancel</Link></Button>
          <Button type="submit" className="sm:min-w-36" disabled={busy}>{busy ? "Saving…" : "Save changes"}</Button>
        </div>
      </form>

      <SendConfirmDialog
        open={pending !== null}
        title="Save and tell donors who pledged?"
        sending={busy}
        confirmLabel="Save and notify"
        onBack={() => setPending(null)}
        onConfirm={() => { if (pending) save(pending.input, pending.notices); }}
        audience={`${told} ${told === 1 ? "donor who pledged" : "donors who pledged"} will be told.`}
        rows={pending ? [
          { label: "Changes", value: <ul>{describeChanges(original, pending.input).map((c) => <li key={c}>{c}</li>)}</ul> },
          ...pending.notices.map((n) => ({ label: `Message to ${n.userIds.length}`, value: <><span className="font-medium">{n.title}</span><br />{n.body}</> })),
        ] : []}
      />
    </div>
  );
}

export function AppealEditClientFromUrl() {
  return <AppealEditClient id={useSearchParams().get("id")} />;
}
