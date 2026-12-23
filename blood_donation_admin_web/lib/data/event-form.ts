import { tidySpaces } from "@/lib/utils/text";
import { addressErrors, formatAddress, sameAddress, type AddressParts } from "@/lib/utils/address";
import { parseCapacity, type EventInput } from "./events";
import { scheduleError, scheduleToIso, type EventSchedule } from "./event-schedule";

/** What the create and edit forms hold, before it is checked. */
export interface EventFormValues {
  name: string;
  organizer: string;
  description: string;
  locationName: string;
  address: AddressParts;
  /**
   * An edited event's address as stored, and the parts read from it. Left as
   * it is, it is saved unchanged (older addresses may lack a postcode).
   */
  storedAddress?: { text: string; parts: AddressParts };
  capacity: string;
  schedule: EventSchedule;
  marker: { lat: number; lng: number } | null;
}

export type EventFormField =
  | "name" | "organizer" | "locationName" | "addressDetails" | "state" | "city" | "postcode" | "marker" | "schedule" | "capacity";

export type EventFormErrors = Partial<Record<EventFormField, string>>;

/**
 * Checks the form, naming what is wrong with each field. `unchangedStartIso` is
 * the stored start of an event being edited, which may stay in the past;
 * `booked` is how many donors already booked it, below which the capacity cannot go.
 */
export function validateEventForm(
  v: EventFormValues,
  now: Date = new Date(),
  unchangedStartIso?: string,
  booked = 0,
): { errors: EventFormErrors; input: EventInput | null } {
  const errors: EventFormErrors = {};
  if (!v.name.trim()) errors.name = "Enter the event name.";
  if (!v.organizer.trim()) errors.organizer = "Enter who is organising the event.";
  if (!v.locationName.trim()) errors.locationName = "Enter the venue name, e.g. Dewan Sivik MBPJ.";
  const keptAddress = v.storedAddress && sameAddress(v.address, v.storedAddress.parts) ? v.storedAddress.text : null;
  if (keptAddress === null) {
    const a = addressErrors(v.address);
    if (a.details) errors.addressDetails = a.details;
    if (a.state) errors.state = a.state;
    if (a.city) errors.city = a.city;
    if (a.postcode) errors.postcode = a.postcode;
  }
  if (!v.marker) errors.marker = "Search the address or tap the map to place the pin.";
  const timeError = scheduleError(v.schedule, now, unchangedStartIso);
  if (timeError) errors.schedule = timeError;
  const maxCapacity = parseCapacity(v.capacity);
  if (maxCapacity === "invalid") errors.capacity = "Enter a whole number of at least 1, or leave it empty for no limit.";
  else if (maxCapacity !== null && maxCapacity < booked) {
    errors.capacity = `${booked} donors have already booked, so the capacity cannot be less than ${booked}.`;
  }

  if (Object.keys(errors).length > 0 || !v.marker || maxCapacity === "invalid") return { errors, input: null };
  return {
    errors,
    input: {
      name: tidySpaces(v.name), organizer: tidySpaces(v.organizer), description: v.description.trim(),
      location: v.marker, locationName: tidySpaces(v.locationName),
      address: keptAddress ?? formatAddress(v.address), state: v.address.state, city: v.address.city, postcode: v.address.postcode,
      ...scheduleToIso(v.schedule), maxCapacity,
    },
  };
}
