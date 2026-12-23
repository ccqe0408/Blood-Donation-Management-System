"use client";
import { useState } from "react";
import dynamic from "next/dynamic";
import Link from "next/link";
import { useRouter } from "next/navigation";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { SendConfirmDialog } from "@/components/ui/send-confirm-dialog";
import { TitleCaseInput } from "@/components/ui/title-case-input";
import { ErrorSummary, invalidClass } from "@/components/ui/form-errors";
import { AddressSearch } from "@/components/events/address-search";
import { AddressFields } from "@/components/ui/address-fields";
import { parseAddress } from "@/lib/utils/address";
import { EventScheduleFields } from "@/components/events/event-schedule-fields";
import { validateEventForm, type EventFormErrors, type EventFormField, type EventFormValues } from "@/lib/data/event-form";
import { eventWhen, type EventInput } from "@/lib/data/events";
import type { PlaceResult } from "@/lib/data/geocode";
import { useUnsavedChangesWarning } from "@/lib/hooks/use-unsaved-changes-warning";
import { cn } from "@/lib/utils/cn";
import { friendlyError } from "@/lib/utils/errors";

const EventMap = dynamic(() => import("@/components/events/event-map").then((m) => m.EventMap), { ssr: false });

/**
 * The last look before a save that notifies donors: who will hear about it and
 * anything to check first, such as another event at the same place that day.
 */
export interface SendPlan {
  title: string;
  audience: string;
  warning?: string;
  confirmLabel?: string;
}

interface EventFormProps {
  initial: EventFormValues;
  mapCenter: { lat: number; lng: number };
  mapLabel: string;
  submitLabel: string;
  savingLabel: string;
  /** Where "Cancel" goes: the page the admin came from. */
  cancelHref: string;
  /** Shown beside the submit button. */
  footerNote?: React.ReactNode;
  /** Earliest day the date picker offers (today unless given). */
  minDate?: string;
  /** Donors who already booked; the capacity cannot go below it. */
  booked?: number;
  /** The stored start of an event being edited; it may stay in the past. */
  unchangedStartIso?: string;
  /** What to show before saving, when the save notifies donors; null saves straight away. */
  prepare?: (input: EventInput) => Promise<SendPlan | null>;
  /** Saves the event and returns the page to go to. Throws when it was not saved. */
  save: (input: EventInput) => Promise<string>;
}

/** Where to move focus for each field's error. */
const FIELD_INPUT: Record<EventFormField, string> = {
  name: "name", organizer: "organizer", locationName: "locationName",
  addressDetails: "address-details", state: "address-state", city: "address-city", postcode: "address-postcode",
  marker: "addressSearch", schedule: "date", capacity: "capacity",
};
const FIELD_ORDER: EventFormField[] = [
  "name", "organizer", "schedule", "capacity", "locationName", "addressDetails", "state", "city", "postcode", "marker",
];
const ADDRESS_FIELD = { details: "addressDetails", state: "state", city: "city", postcode: "postcode" } as const;

function FieldError({ message }: { message?: string }) {
  return message ? <p className="text-xs text-destructive">{message}</p> : null;
}

/** One part of the form: what it is on the left, its fields on the right (stacked on small screens). */
function FormSection({ title, description, children }: { title: string; description: string; children: React.ReactNode }) {
  return (
    <section className="grid grid-cols-[minmax(0,1fr)] gap-5 p-4 sm:p-6 lg:grid-cols-[260px_minmax(0,1fr)] lg:gap-10">
      <div className="space-y-1">
        <h2 className="text-sm font-semibold">{title}</h2>
        <p className="text-sm text-muted-foreground">{description}</p>
      </div>
      <div className="min-w-0 space-y-4">{children}</div>
    </section>
  );
}

/** The create and edit event form. */
export function EventForm(props: EventFormProps) {
  const { initial, prepare, save } = props;
  const router = useRouter();
  const [values, setValues] = useState(initial);
  const [errors, setErrors] = useState<EventFormErrors>({});
  const [saveError, setSaveError] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);
  const [saved, setSaved] = useState(false);
  const [pending, setPending] = useState<{ input: EventInput; plan: SendPlan } | null>(null);

  useUnsavedChangesWarning(!saved && JSON.stringify(values) !== JSON.stringify(initial));

  /** Changes fields and clears the errors shown for them. */
  function update(changes: Partial<EventFormValues>, fields: EventFormField[]) {
    setValues((v) => ({ ...v, ...changes }));
    setErrors((e) => {
      const next = { ...e };
      for (const f of fields) delete next[f];
      return next;
    });
  }

  /**
   * A searched place moves the pin and, when its postcode is known, picks the
   * state, city and postcode; the street part is filled only if still empty.
   */
  function pickPlace(place: PlaceResult) {
    const [venue, ...rest] = place.label.split(",");
    const found = parseAddress(rest.join(","));
    const changes: Partial<EventFormValues> = { marker: { lat: place.lat, lng: place.lng } };
    if (!values.locationName.trim()) changes.locationName = venue.trim();
    if (found.postcode) {
      changes.address = { ...found, details: values.address.details.trim() ? values.address.details : found.details };
    } else if (found.state && !values.address.state) {
      changes.address = { ...values.address, state: found.state };
    }
    update(changes, ["marker", "locationName", "addressDetails", "state", "city", "postcode"]);
  }

  async function commit(input: EventInput) {
    setSaving(true);
    setSaveError(null);
    try {
      const next = await save(input);
      setSaved(true);
      router.push(next);
    } catch (err) {
      setPending(null);
      setSaveError(friendlyError(err, "Could not save the event."));
      setSaving(false);
    }
  }

  async function onSubmit(e: React.FormEvent) {
    e.preventDefault();
    const { errors: found, input } = validateEventForm(values, new Date(), props.unchangedStartIso, props.booked);
    setErrors(found);
    if (!input) {
      const first = FIELD_ORDER.find((f) => found[f]);
      if (first) {
        const el = document.getElementById(FIELD_INPUT[first]);
        el?.scrollIntoView?.({ block: "center", behavior: "smooth" });
        el?.focus({ preventScroll: true });
      }
      return;
    }
    if (prepare) {
      setSaving(true);
      try {
        const plan = await prepare(input);
        if (plan) {
          setPending({ input, plan });
          return;
        }
      } catch (err) {
        setSaveError(friendlyError(err, "Could not work out who will be notified."));
        return;
      } finally {
        setSaving(false);
      }
    }
    commit(input);
  }

  const invalid = (field: EventFormField) => invalidClass(errors[field]);
  const errorCount = Object.keys(errors).length;

  return (
    <form onSubmit={onSubmit} noValidate className="space-y-4">
      <ErrorSummary errors={errors} />
      <div className="divide-y rounded-xl border bg-card shadow-[0_1px_2px_rgba(17,17,19,0.04)]">
        <FormSection title="Event details" description="Shown to donors in the event list and on the event page of the donor app.">
          <div className="grid gap-4 md:grid-cols-2">
            <div className="space-y-2">
              <Label htmlFor="name">Event name</Label>
              <TitleCaseInput id="name" className={invalid("name")} aria-invalid={!!errors.name}
                placeholder="e.g. Year-End Blood Donation Drive"
                value={values.name} onValueChange={(name) => update({ name }, ["name"])} />
              <FieldError message={errors.name} />
            </div>
            <div className="space-y-2">
              <Label htmlFor="organizer">Organizer</Label>
              <TitleCaseInput id="organizer" className={invalid("organizer")} aria-invalid={!!errors.organizer}
                placeholder="e.g. Pusat Darah Negara"
                value={values.organizer} onValueChange={(organizer) => update({ organizer }, ["organizer"])} />
              <FieldError message={errors.organizer} />
            </div>
          </div>
          <div className="space-y-2">
            <Label htmlFor="description">Description <span className="font-normal text-muted-foreground">(optional)</span></Label>
            <textarea
              id="description"
              className="flex min-h-[96px] w-full rounded-lg border border-input bg-transparent px-3 py-2 text-sm shadow-sm placeholder:text-muted-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring"
              rows={4}
              placeholder="What donors should know: what to bring, eating beforehand, age limits."
              value={values.description}
              onChange={(e) => update({ description: e.target.value }, [])}
            />
          </div>
        </FormSection>

        <FormSection title="Date and capacity" description="An event runs within one day, in Malaysia time. Bookings close when it is full.">
          <EventScheduleFields
            value={values.schedule}
            onChange={(schedule) => update({ schedule }, ["schedule"])}
            minDate={props.minDate}
          />
          <FieldError message={errors.schedule} />
          <div className="space-y-2 md:max-w-[calc((100%-2rem)/3)]">
            <Label htmlFor="capacity">Capacity</Label>
            <Input id="capacity" type="number" min={1} placeholder="No limit" className={invalid("capacity")}
              aria-invalid={!!errors.capacity}
              value={values.capacity} onChange={(e) => update({ capacity: e.target.value }, ["capacity"])} />
            {errors.capacity
              ? <FieldError message={errors.capacity} />
              : <p className="text-xs text-muted-foreground">Leave empty for no limit on bookings.{props.booked ? ` ${props.booked} booked so far.` : ""}</p>}
          </div>
        </FormSection>

        <FormSection title="Location" description="Search for the venue, or click the map to place the pin. Donors are directed to the pin.">
          <AddressSearch onPick={pickPlace} />
          <div className="space-y-4">
            <div className="space-y-2">
              <Label htmlFor="locationName">Venue name</Label>
              <TitleCaseInput id="locationName" className={invalid("locationName")} aria-invalid={!!errors.locationName}
                placeholder="e.g. Mid Valley Southkey (Centre Court)"
                value={values.locationName} onValueChange={(locationName) => update({ locationName }, ["locationName"])} />
              <FieldError message={errors.locationName} />
            </div>
            <div>
              <AddressFields
                id="address"
                value={values.address}
                onChange={(address, changed) => update({ address }, changed.map((k) => ADDRESS_FIELD[k]))}
                errors={{ details: errors.addressDetails, state: errors.state, city: errors.city, postcode: errors.postcode }}
              />
            </div>
          </div>
          <div className="space-y-2">
            <Label>{props.mapLabel}</Label>
            <div className={cn("rounded-xl", errors.marker && "ring-2 ring-destructive")}>
              <EventMap
                center={values.marker ?? props.mapCenter}
                marker={values.marker}
                onPick={(marker) => update({ marker }, ["marker"])}
                className="h-[380px]"
              />
            </div>
            <FieldError message={errors.marker} />
          </div>
        </FormSection>

        <div className="flex flex-col gap-3 rounded-b-xl bg-background px-6 py-4 sm:flex-row sm:items-center sm:justify-between">
          <div className="space-y-1 text-xs text-muted-foreground">
            {errorCount > 0 && <p className="text-sm text-destructive">{errorCount === 1 ? "1 field needs changing." : `${errorCount} fields need changing.`}</p>}
            {saveError && <p className="text-sm text-destructive" role="alert">{saveError}</p>}
            {props.footerNote && <p>{props.footerNote}</p>}
          </div>
          <div className="flex shrink-0 flex-col-reverse gap-2 sm:flex-row">
            <Button asChild variant="outline"><Link href={props.cancelHref}>Cancel</Link></Button>
            <Button type="submit" className="sm:min-w-36" disabled={saving}>{saving ? props.savingLabel : props.submitLabel}</Button>
          </div>
        </div>
      </div>

      <SendConfirmDialog
        open={pending !== null}
        title={pending?.plan.title ?? ""}
        audience={pending?.plan.audience ?? ""}
        warning={pending?.plan.warning}
        confirmLabel={pending?.plan.confirmLabel}
        sending={saving}
        onBack={() => setPending(null)}
        onConfirm={() => { const p = pending; if (p) commit(p.input); }}
        rows={pending ? [
          { label: "Event", value: pending.input.name },
          { label: "Organizer", value: pending.input.organizer },
          { label: "When", value: eventWhen(pending.input.startTime, pending.input.endTime, "en") },
          { label: "Capacity", value: pending.input.maxCapacity ?? "No limit" },
          { label: "Venue", value: pending.input.locationName },
          { label: "Address", value: pending.input.address },
        ] : []}
      >
        {pending && <EventMap center={pending.input.location} marker={pending.input.location} className="h-[160px]" />}
      </SendConfirmDialog>
    </form>
  );
}
