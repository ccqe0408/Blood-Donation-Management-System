"use client";
import { useState } from "react";
import { useRequireAdmin } from "@/lib/auth/session";
import { EVENT_NOTIFY_RADIUS_KM, createEvent, findClashingEvents, nearbyDonorIds, type EventInput } from "@/lib/data/events";
import { defaultSchedule } from "@/lib/data/event-schedule";
import { PageBody, PageHeader } from "@/components/ui/page-header";
import { EMPTY_ADDRESS } from "@/lib/utils/address";
import { EventForm, type SendPlan } from "@/components/events/event-form";

const DEFAULT_CENTER = { lat: 3.139, lng: 101.6869 };

/** How many donors will hear about the event, and any other event at the same venue that day. */
async function sendPlan(input: EventInput): Promise<SendPlan> {
  const [clashes, donors] = await Promise.all([findClashingEvents(input), nearbyDonorIds(input.location)]);
  const names = clashes.map((c) => `"${c.name}"`).join(", ");
  return {
    title: "Create this event?",
    audience: `About ${donors.length} ${donors.length === 1 ? "donor" : "donors"} will be notified.`,
    warning: clashes.length > 0 ? `${names} is already scheduled at ${clashes[0].locationName} on the same day.` : undefined,
    confirmLabel: "Create and notify",
  };
}

export default function CreateEventPage() {
  const admin = useRequireAdmin();
  const [initial] = useState(() => ({
    name: "", organizer: "", description: "", locationName: "", address: EMPTY_ADDRESS, capacity: "",
    schedule: defaultSchedule(), marker: null,
  }));

  return (
    <PageBody>
      <PageHeader title="New event" description="Plan a blood donation drive. Donors near the pin are told about it." back={{ href: "/events", label: "Events" }} />
      <EventForm
        initial={initial}
        mapCenter={DEFAULT_CENTER}
        mapLabel="Click the map to place the pin"
        submitLabel="Create event"
        cancelHref="/events"
        savingLabel="Creating…"
        footerNote={`Donors within ${EVENT_NOTIFY_RADIUS_KM} km of the pin, and donors who have not shared a location, will be notified.`}
        prepare={sendPlan}
        save={async (input) => {
          const { id, notified } = await createEvent(input, admin.id);
          return `/events/view?id=${id}${notified ? "" : "&notice=not-notified"}`;
        }}
      />
    </PageBody>
  );
}
