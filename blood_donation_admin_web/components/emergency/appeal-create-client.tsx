"use client";
import { useMemo, useState } from "react";
import dynamic from "next/dynamic";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { collection, type DocumentData, type QueryDocumentSnapshot } from "firebase/firestore";
import { Plus, X } from "lucide-react";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { AppealTypePicker, BankContactFields, NotesField, UrgencyPicker } from "@/components/emergency/appeal-form-parts";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { SendConfirmDialog } from "@/components/ui/send-confirm-dialog";
import { TitleCaseInput } from "@/components/ui/title-case-input";
import { ErrorSummary, FieldError, focusFirstError, invalidClass, type FieldErrors } from "@/components/ui/form-errors";
import { AddressFields } from "@/components/ui/address-fields";
import { EMPTY_ADDRESS, addressFieldErrors, formatAddress, parseAddress, type AddressParts } from "@/lib/utils/address";

const ADDRESS_ERROR = { details: "addressDetails", state: "state", city: "city", postcode: "postcode" } as const;
const ADDRESS_IDS = { addressDetails: "address-details", state: "address-state", city: "address-city", postcode: "address-postcode" };
import { useRequireAdmin } from "@/lib/auth/session";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import {
  ALERT_RADIUS_KM, APPEAL_TYPE_LABELS, EMPTY_BANK_CONTACT, URGENCY_LABELS, appealFromDoc, appealNumbers, bankContactErrors, bankContactOf,
  compatibleDonorTypes, createAppeals, displayStatus, parseAppealType, parseUnits, planAppealAlerts, suggestedUrgency, tidyBankContact,
  type AlertPlan, type AppealDraft, type AppealRecord, type AppealType, type AppealUrgency, type BankContact,
} from "@/lib/data/appeals";
import { BLOOD_TYPES } from "@/lib/utils/blood-type-colors";
import { cn } from "@/lib/utils/cn";
import { formatDateTime } from "@/lib/utils/format";
import { sameName, tidySpaces } from "@/lib/utils/text";
import { PageHeader } from "@/components/ui/page-header";
import { friendlyError } from "@/lib/utils/errors";

const EventMap = dynamic(() => import("@/components/events/event-map").then((m) => m.EventMap), { ssr: false });

const DEFAULT_CENTER = { lat: 3.139, lng: 101.6869 };

/** A datetime-local value (local time) [days] from now. */
function localInputValue(days: number): string {
  const d = new Date(Date.now() + days * 24 * 60 * 60 * 1000);
  d.setMinutes(d.getMinutes() - d.getTimezoneOffset());
  return d.toISOString().slice(0, 16);
}

export type StockLevel = "low" | "medium";

interface Line { bloodType: string; units: string }

interface BloodBank { name: string; address: AddressParts; location: { lat: number; lng: number }; contact: BankContact }

const hasContact = (c: BankContact) => Object.values(c).some(Boolean);

/** The phone and hours last filled in for this blood bank; empty when there are none. */
export function lastBankContact(appeals: AppealRecord[], hospital: string): BankContact {
  const last = [...appeals]
    .sort((x, y) => y.createdAt.localeCompare(x.createdAt))
    .find((a) => sameName(a.hospital, hospital) && hasContact(bankContactOf(a)));
  return last ? bankContactOf(last) : EMPTY_BANK_CONTACT;
}

/** Blood banks earlier appeals used, newest first, each name once whatever its case. */
export function previousBloodBanks(appeals: AppealRecord[]): BloodBank[] {
  const banks: BloodBank[] = [];
  for (const a of [...appeals].sort((x, y) => y.createdAt.localeCompare(x.createdAt))) {
    if (!a.location || !a.hospital.trim() || banks.some((b) => sameName(b.name, a.hospital))) continue;
    const parts = parseAddress(a.hospitalAddress);
    banks.push({
      name: tidySpaces(a.hospital),
      address: a.state && a.city && a.postcode ? { ...parts, state: a.state, city: a.city, postcode: a.postcode } : parts,
      location: a.location,
      contact: lastBankContact(appeals, a.hospital),
    });
  }
  return banks;
}

function mapAppeal(snap: QueryDocumentSnapshot<DocumentData>) {
  return appealFromDoc(snap.id, snap.data());
}

interface Review { draft: AppealDraft; plan: AlertPlan; duplicates: AppealRecord[] }

/**
 * Everything wrong with the form at once, by field: `type-0`, `units-0`, ...
 * for each blood type row, then deadline, hospital, address and marker.
 */
export function appealFormErrors(
  v: { lines: Line[]; deadline: string; hospital: string; address: AddressParts; marker: unknown; contact?: BankContact },
  now: Date = new Date(),
): FieldErrors {
  const errors: FieldErrors = {};
  v.lines.forEach((l, i) => {
    if (!l.bloodType) errors[`type-${i}`] = "Choose a blood type.";
    if (parseUnits(l.units) === null) errors[`units-${i}`] = "Enter a whole number of units from 1 to 500.";
  });
  const due = new Date(v.deadline);
  if (Number.isNaN(due.getTime())) errors.deadline = "Enter the deadline.";
  else if (due <= now) errors.deadline = "The deadline must be in the future.";
  if (!v.hospital.trim()) errors.hospital = "Enter the blood bank or hospital.";
  Object.assign(errors, addressFieldErrors(v.address));
  if (!v.marker) errors.marker = "Click the map to place the pin, or choose a blood bank used before.";
  if (v.contact) Object.assign(errors, bankContactErrors(v.contact));
  return errors;
}

export function AppealCreateClient({ initialBloodTypes, initialAppealType, initialStock }: {
  initialBloodTypes: string[];
  initialAppealType?: string | null;
  initialStock?: StockLevel | null;
}) {
  const router = useRouter();
  const admin = useRequireAdmin();
  const appealsQuery = useMemo(() => collection(firestore, "emergencyAppeals"), []);
  const { data: appeals } = useFirestoreQuery(appealsQuery, mapAppeal);
  const banks = useMemo(() => previousBloodBanks(appeals), [appeals]);
  const numbers = useMemo(() => appealNumbers(appeals), [appeals]);

  const [lines, setLines] = useState<Line[]>(() => {
    const types = initialBloodTypes.filter((t, i, all) => (BLOOD_TYPES as readonly string[]).includes(t) && all.indexOf(t) === i);
    return types.length > 0 ? types.map((bloodType) => ({ bloodType, units: "" })) : [{ bloodType: "", units: "" }];
  });
  const [appealType, setAppealType] = useState<AppealType>(() => parseAppealType(initialAppealType));
  const [urgency, setUrgency] = useState<AppealUrgency>(() => suggestedUrgency(parseAppealType(initialAppealType), initialStock));
  const [urgencyChosen, setUrgencyChosen] = useState(false);
  const [deadline, setDeadline] = useState(() => localInputValue(3));
  const [hospital, setHospital] = useState("");
  const [address, setAddress] = useState<AddressParts>(EMPTY_ADDRESS);
  const [description, setDescription] = useState("");
  const [contact, setContact] = useState<BankContact>(EMPTY_BANK_CONTACT);
  /** The phone and hours filled in for the admin, to tell them from typed ones. */
  const [filledContact, setFilledContact] = useState<BankContact>(EMPTY_BANK_CONTACT);
  const [marker, setMarker] = useState<{ lat: number; lng: number } | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [fieldErrors, setFieldErrors] = useState<FieldErrors>({});
  /** Clears a field's error once the admin changes it. */
  const fixed = (...keys: string[]) => setFieldErrors((e) => {
    if (!keys.some((k) => e[k])) return e;
    const next = { ...e };
    for (const k of keys) delete next[k];
    return next;
  });
  const [checking, setChecking] = useState(false);
  const [review, setReview] = useState<Review | null>(null);
  const [sending, setSending] = useState(false);

  const usedTypes = lines.map((l) => l.bloodType).filter(Boolean);

  function setLine(i: number, change: Partial<Line>) {
    setLines((ls) => ls.map((l, j) => (j === i ? { ...l, ...change } : l)));
    fixed(...("bloodType" in change ? [`type-${i}`] : []), ...("units" in change ? [`units-${i}`] : []));
  }

  function chooseType(type: AppealType) {
    setAppealType(type);
    // Until the admin picks an urgency themself, it follows the type.
    if (!urgencyChosen) setUrgency(suggestedUrgency(type, type === "low_inventory" ? initialStock : null));
  }

  function fillContact(next: BankContact) {
    setContact(next);
    setFilledContact(next);
    fixed("bankPhone", "hoursEn");
  }

  /**
   * A blood bank typed by name also gets the phone and hours last filled in for
   * it, and loses those filled in for another one; typed ones are kept.
   */
  function leaveHospital() {
    const typed = (Object.keys(contact) as (keyof BankContact)[]).some((k) => contact[k] !== filledContact[k]);
    if (!typed) fillContact(lastBankContact(appeals, hospital));
  }

  function chooseBank(index: string) {
    const bank = banks[Number(index)];
    if (!bank) return;
    setHospital(bank.name);
    setAddress(bank.address);
    setMarker(bank.location);
    fillContact(bank.contact);
    fixed("hospital", "addressDetails", "state", "city", "postcode", "marker");
  }

  async function onSubmit(e: React.FormEvent) {
    e.preventDefault();
    const found = appealFormErrors({ lines, deadline, hospital, address, marker, contact });
    setFieldErrors(found);
    setError(null);
    if (Object.keys(found).length > 0 || !marker) {
      const order = [...lines.flatMap((_, i) => [`type-${i}`, `units-${i}`]), "deadline", "hospital", "addressDetails", "state", "city", "postcode", "bankPhone", "hoursEn", "marker"];
      const ids: Record<string, string> = { marker: "appeal-map", ...ADDRESS_IDS };
      lines.forEach((_, i) => { ids[`type-${i}`] = `line-type-${i}`; ids[`units-${i}`] = `line-units-${i}`; });
      focusFirstError(found, order, ids);
      return;
    }
    const parsed = lines.map((l) => ({ bloodType: l.bloodType, unitsNeeded: parseUnits(l.units) }));
    const expiredAt = new Date(deadline);
    const draft: AppealDraft = {
      lines: parsed.map((l) => ({ bloodType: l.bloodType, unitsNeeded: l.unitsNeeded! })),
      appealType, urgency, expiredAt: expiredAt.toISOString(),
      hospital: tidySpaces(hospital), hospitalAddress: formatAddress(address),
      state: address.state, city: address.city, postcode: address.postcode, location: marker, description: description.trim(),
      ...tidyBankContact(contact),
    };
    const now = new Date();
    const duplicates = appeals.filter((a) =>
      displayStatus(a, now) === "active" && sameName(a.hospital, draft.hospital) && usedTypes.includes(a.bloodType));
    setError(null);
    setChecking(true);
    try {
      const plan = await planAppealAlerts(usedTypes, marker);
      setReview({ draft, plan, duplicates });
    } catch (err) {
      setError(friendlyError(err, "Could not work out which donors to alert."));
    } finally {
      setChecking(false);
    }
  }

  async function send() {
    if (!review) return;
    setSending(true);
    try {
      const ids = await createAppeals(review.draft, review.plan, admin.id);
      router.push(ids.length === 1 ? `/emergency/view?id=${ids[0]}` : "/emergency?tab=active");
    } catch (err) {
      setReview(null);
      setError(friendlyError(err, "Could not create the appeal."));
      setSending(false);
    }
  }

  const reach = review?.plan.size ?? 0;

  return (
    <div className="space-y-6 p-4 sm:p-6 lg:p-8">
      <PageHeader
        title="New appeal"
        description={`Donors of a compatible blood type within ${ALERT_RADIUS_KM} km who are able to donate will be alerted in the app.`}
        back={{ href: "/emergency", label: "Appeals" }}
      />
      <form onSubmit={onSubmit} className="space-y-6" noValidate>
        <ErrorSummary errors={fieldErrors} />
        <div className="grid grid-cols-[minmax(0,1fr)] gap-6 lg:grid-cols-2 items-start">
          <Card>
            <CardContent className="p-6 space-y-5">
              <h2 className="font-semibold">What is needed</h2>
              <fieldset className="space-y-2">
                <legend className="text-sm font-medium">Blood types and units</legend>
                <p className="text-xs text-muted-foreground">Each blood type is saved as its own appeal, with its own progress. Donors get one alert listing the types they can give.</p>
                {lines.map((line, i) => (
                  <div key={i} className="space-y-1">
                    <div className="flex items-center gap-2">
                      <select
                        id={`line-type-${i}`}
                        aria-label={`Blood type ${i + 1}`}
                        aria-invalid={!!fieldErrors[`type-${i}`]}
                        className={cn("h-9 w-24 rounded-lg border border-input bg-card px-2 text-sm font-semibold", invalidClass(fieldErrors[`type-${i}`]))}
                        value={line.bloodType}
                        onChange={(e) => setLine(i, { bloodType: e.target.value })}
                      >
                        <option value="">Type</option>
                        {BLOOD_TYPES.map((t) => (
                          <option key={t} value={t} disabled={t !== line.bloodType && usedTypes.includes(t)}>{t}</option>
                        ))}
                      </select>
                      <Input
                        id={`line-units-${i}`}
                        aria-invalid={!!fieldErrors[`units-${i}`]}
                        aria-label={`Units needed${line.bloodType ? ` for ${line.bloodType}` : ` (row ${i + 1})`}`}
                        type="number"
                        min={1}
                        max={500}
                        placeholder="Units (donors)"
                        className={cn("w-36", invalidClass(fieldErrors[`units-${i}`]))}
                        value={line.units}
                        onChange={(e) => setLine(i, { units: e.target.value })}
                      />
                      {lines.length > 1 && (
                        <Button
                          type="button"
                          variant="ghost"
                          size="icon"
                          aria-label={`Remove ${line.bloodType || `row ${i + 1}`}`}
                          onClick={() => { setLines((ls) => ls.filter((_, j) => j !== i)); setFieldErrors({}); }}
                        >
                          <X />
                        </Button>
                      )}
                    </div>
                    <FieldError message={fieldErrors[`type-${i}`]} />
                    <FieldError message={fieldErrors[`units-${i}`]} />
                    {line.bloodType && (
                      <p className="text-xs text-muted-foreground">Donors who can give: {compatibleDonorTypes(line.bloodType).join(", ")}</p>
                    )}
                  </div>
                ))}
                {lines.length < BLOOD_TYPES.length && (
                  <Button type="button" variant="outline" size="sm" onClick={() => setLines((ls) => [...ls, { bloodType: "", units: "" }])}>
                    <Plus />Add blood type
                  </Button>
                )}
              </fieldset>
              <AppealTypePicker value={appealType} onChange={chooseType} />
              <UrgencyPicker value={urgency} onChange={(u) => { setUrgency(u); setUrgencyChosen(true); }} />
              <div className="space-y-2 sm:max-w-[50%]">
                <Label htmlFor="deadline">Deadline</Label>
                <Input id="deadline" type="datetime-local" aria-invalid={!!fieldErrors.deadline} className={invalidClass(fieldErrors.deadline)}
                  value={deadline} onChange={(e) => { setDeadline(e.target.value); fixed("deadline"); }} />
                <FieldError message={fieldErrors.deadline} />
              </div>
              <NotesField value={description} onChange={setDescription} />
            </CardContent>
          </Card>
          <Card>
            <CardContent className="p-6 space-y-4">
              <h2 className="font-semibold">Where to donate</h2>
              {banks.length > 0 && (
                <div className="space-y-2">
                  <Label htmlFor="previousBank">Blood bank used before</Label>
                  <select
                    id="previousBank"
                    className="h-9 w-full rounded-lg border border-input bg-card px-2 text-sm"
                    value=""
                    onChange={(e) => chooseBank(e.target.value)}
                  >
                    <option value="">Choose one to fill in its name, address, phone, hours and pin…</option>
                    {banks.map((b, i) => <option key={b.name} value={i}>{b.name}</option>)}
                  </select>
                </div>
              )}
              <div className="space-y-2">
                <Label htmlFor="hospital">Blood bank / hospital</Label>
                <TitleCaseInput id="hospital" aria-invalid={!!fieldErrors.hospital} className={invalidClass(fieldErrors.hospital)}
                  value={hospital} onValueChange={(v) => { setHospital(v); fixed("hospital"); }} onBlur={leaveHospital} />
                <FieldError message={fieldErrors.hospital} />
              </div>
              <AddressFields
                id="address"
                value={address}
                onChange={(v, changed) => { setAddress(v); fixed(...changed.map((k) => ADDRESS_ERROR[k])); }}
                errors={{ details: fieldErrors.addressDetails, state: fieldErrors.state, city: fieldErrors.city, postcode: fieldErrors.postcode }}
              />
              <BankContactFields
                value={contact}
                errors={fieldErrors}
                onChange={(change) => { setContact((c) => ({ ...c, ...change })); fixed(...Object.keys(change), ...("hoursMs" in change ? ["hoursEn"] : [])); }}
              />
              <div className="space-y-2">
                <Label>Tap map to select location</Label>
                <div id="appeal-map" tabIndex={-1} className={cn("rounded-xl outline-none", fieldErrors.marker && "ring-2 ring-destructive")}>
                  <EventMap center={DEFAULT_CENTER} marker={marker} onPick={(m) => { setMarker(m); fixed("marker"); }} />
                </div>
                {fieldErrors.marker
                  ? <FieldError message={fieldErrors.marker} />
                  : !marker && <p className="text-xs text-muted-foreground">Click the map to place the pin.</p>}
              </div>
            </CardContent>
          </Card>
        </div>
        {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
        <div className="flex justify-end">
          <Button type="submit" className="w-full sm:w-56 bg-destructive hover:bg-destructive/90" disabled={checking || sending}>
            {checking ? "Checking…" : "Review and send"}
          </Button>
        </div>
      </form>

      <SendConfirmDialog
        open={review !== null}
        title={review && review.draft.lines.length > 1 ? `Create ${review.draft.lines.length} appeals?` : "Create this appeal?"}
        sending={sending}
        onBack={() => setReview(null)}
        onConfirm={send}
        audience={reach === 0
          ? "No donors match right now. The appeal is still listed in the donor app."
          : `About ${reach} ${reach === 1 ? "donor" : "donors"} will be notified.`}
        warning={review && review.duplicates.length > 0 && (
          <div className="space-y-1">
            {review.duplicates.map((d) => (
              <p key={d.id}>
                {d.hospital} already has an active {d.bloodType} appeal ({numbers.get(d.id)}).{" "}
                <Link href={`/emergency/view?id=${d.id}`} target="_blank" className="font-medium underline underline-offset-2">Open it</Link>
                {" "}to update that one, or confirm to create another.
              </p>
            ))}
          </div>
        )}
        rows={review ? [
          {
            label: "Blood needed",
            value: (
              <ul>
                {review.draft.lines.map((l) => <li key={l.bloodType}><span className="font-semibold">{l.bloodType}</span> · {l.unitsNeeded} units</li>)}
              </ul>
            ),
          },
          { label: "Type", value: APPEAL_TYPE_LABELS[review.draft.appealType] },
          { label: "Urgency", value: URGENCY_LABELS[review.draft.urgency] },
          { label: "Deadline", value: formatDateTime(review.draft.expiredAt) },
          { label: "Blood bank", value: review.draft.hospital },
          { label: "Address", value: review.draft.hospitalAddress },
          { label: "Phone", value: review.draft.bankPhone || "Not filled in" },
          { label: "Donation hours", value: review.draft.hoursEn ? <>{review.draft.hoursEn}{review.draft.hoursMs && <><br />{review.draft.hoursMs}</>}</> : "Not filled in" },
          ...(review.draft.description ? [{ label: "Notes", value: <span className="whitespace-pre-line">{review.draft.description}</span> }] : []),
        ] : []}
      >
        {review && <EventMap center={review.draft.location} marker={review.draft.location} className="h-[160px]" />}
      </SendConfirmDialog>
    </div>
  );
}

/** Reads ?bloodType=A+,B+ (the dashboard's low-stock alerts), ?type= and ?stock=low|medium. */
export function AppealCreateClientFromUrl() {
  const params = useSearchParams();
  const stock = params.get("stock");
  return (
    <AppealCreateClient
      initialBloodTypes={(params.get("bloodType") ?? "").split(",").filter(Boolean)}
      initialAppealType={params.get("type")}
      initialStock={stock === "low" || stock === "medium" ? stock : null}
    />
  );
}
