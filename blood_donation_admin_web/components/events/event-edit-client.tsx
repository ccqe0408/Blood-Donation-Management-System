"use client";
import { useMemo, useState } from "react";
import { useSearchParams } from "next/navigation";
import { doc } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import Link from "next/link";
import {
  bookedUserIds, derivedStatus, eventFromDoc, findClashingEvents, keyFieldsChanged, updateEvent, type EventInput, type EventRecord,
} from "@/lib/data/events";
import { scheduleFromIso, toDateInput } from "@/lib/data/event-schedule";
import { EventForm, type SendPlan } from "@/components/events/event-form";
import { PageBody, PageHeader } from "@/components/ui/page-header";
import { storedAddressValues } from "@/lib/utils/address";
import { friendlyError } from "@/lib/utils/errors";
import { useCrumb } from "@/components/nav/breadcrumb";

export function EventEditClient({ id }: { id: string | null }) {
  const ref = useMemo(() => (id ? doc(firestore, "events", id) : null), [id]);
  const { data: event, loading, error } = useFirestoreDoc(ref, (snap) => eventFromDoc(snap.id, snap.data()!));

  useCrumb(event ? `Edit · ${event.name}` : null);

  if (loading) return <div className="p-8 text-muted-foreground">Loading…</div>;
  if (error) return <div className="p-8 text-destructive">Could not load the event: {friendlyError(error)}</div>;
  if (!event) return <div className="p-8 text-muted-foreground">Event not found</div>;
  const status = derivedStatus(event);
  if (status === "completed" || status === "cancelled" || status === "voided") {
    return (
      <div className="p-8 space-y-2">
        <p className="text-muted-foreground">
          {status === "completed" ? "This event is over" : status === "voided" ? "This event was voided" : "This event was cancelled"}, so it can no longer be edited.
        </p>
        <Link className="text-sm underline" href={`/events/view?id=${event.id}`}>Back to the event</Link>
      </div>
    );
  }
  return <EventEditForm original={event} />;
}

function EventEditForm({ original }: { original: EventRecord }) {
  const [initial] = useState(() => ({
    name: original.name, organizer: original.organizer, description: original.description,
    locationName: original.locationName,
    ...storedAddressValues(original.address, original),
    capacity: original.maxCapacity?.toString() ?? "",
    schedule: scheduleFromIso(original.startTime, original.endTime),
    marker: original.location,
  }));
  // An event that has already started keeps its own day selectable.
  const earliestDate = [toDateInput(new Date()), initial.schedule.date].sort()[0];

  /** Booked donors are told about a new time or place; another event at the same place that day is flagged. */
  async function prepare(input: EventInput): Promise<SendPlan | null> {
    if (!keyFieldsChanged(original, input)) return null;
    const [clashes, booked] = await Promise.all([findClashingEvents(input, original.id), bookedUserIds(original.id)]);
    return {
      title: "Save the new time or place?",
      audience: booked.length === 0
        ? "No one has booked yet, so no one is notified."
        : `${booked.length} booked ${booked.length === 1 ? "donor" : "donors"} will be told about the change.`,
      warning: clashes.length > 0
        ? `${clashes.map((c) => `"${c.name}"`).join(", ")} is also at ${clashes[0].locationName} that day.`
        : undefined,
      confirmLabel: booked.length === 0 ? "Save changes" : "Save and notify",
    };
  }

  return (
    <PageBody>
      <PageHeader title="Edit event" description="Donors who booked are told about changes to the time or place." back={{ href: `/events/view?id=${original.id}`, label: original.name }} />
      <EventForm
        initial={initial}
        mapCenter={original.location}
        mapLabel="Click the map to move the pin"
        submitLabel="Save changes"
        cancelHref={`/events/view?id=${original.id}`}
        savingLabel="Saving…"
        minDate={earliestDate}
        unchangedStartIso={original.startTime}
        booked={original.currentBookings}
        prepare={prepare}
        save={async (input) => {
          const { notified } = await updateEvent(original, input);
          return `/events/view?id=${original.id}${notified ? "" : "&notice=not-notified"}`;
        }}
      />
    </PageBody>
  );
}

/** Reads the id from ?id= (see the route's page.tsx for why). */
export function EventEditClientFromUrl() {
  return <EventEditClient id={useSearchParams().get("id")} />;
}
