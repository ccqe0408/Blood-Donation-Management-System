import { describe, expect, it, vi } from "vitest";
import { validateEventForm, type EventFormValues } from "@/lib/data/event-form";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));

const now = new Date("2026-11-01T12:00:00+08:00");
const filled = (changes: Partial<EventFormValues> = {}): EventFormValues => ({
  name: "Campus Drive", organizer: "Hospital", description: "", locationName: "Hall", address: { details: "No 1, Jalan Universiti", state: "Johor", city: "Johor Bahru", postcode: "81310" },
  capacity: "", schedule: { date: "2026-11-02", start: "09:00", end: "17:00" }, marker: { lat: 1.5, lng: 103.7 },
  ...changes,
});

describe("validateEventForm", () => {
  it("turns a filled form into the event to save", () => {
    const { errors, input } = validateEventForm(filled({ name: "  Campus Drive  ", capacity: "80" }), now);
    expect(errors).toEqual({});
    expect(input).toMatchObject({
      name: "Campus Drive", maxCapacity: 80,
      address: "No 1, Jalan Universiti, 81310 Johor Bahru, Johor", state: "Johor", city: "Johor Bahru", postcode: "81310", startTime: "2026-11-02T01:00:00.000Z", endTime: "2026-11-02T09:00:00.000Z",
    });
  });

  it("names each field that is wrong, treating spaces as empty", () => {
    const { errors, input } = validateEventForm(filled({
      name: "   ", organizer: "", locationName: " ", address: { details: " ", state: "", city: "", postcode: "" }, marker: null, capacity: "0",
      schedule: { date: "2026-11-02", start: "17:00", end: "09:00" },
    }), now);
    expect(input).toBeNull();
    expect(Object.keys(errors).sort()).toEqual(["addressDetails", "capacity", "city", "locationName", "marker", "name", "organizer", "postcode", "schedule", "state"]);
    expect(errors.capacity).toMatch(/leave it empty for no limit/);
  });

  it("allows no capacity limit", () => {
    expect(validateEventForm(filled({ capacity: "" }), now).input?.maxCapacity).toBeNull();
  });

  it("will not let the capacity drop below the donors who already booked", () => {
    expect(validateEventForm(filled({ capacity: "30" }), now, undefined, 40).errors.capacity)
      .toBe("40 donors have already booked, so the capacity cannot be less than 40.");
    expect(validateEventForm(filled({ capacity: "40" }), now, undefined, 40).errors.capacity).toBeUndefined();
    expect(validateEventForm(filled({ capacity: "" }), now, undefined, 40).errors.capacity).toBeUndefined();
  });
});

describe("stored addresses", () => {
  const stored = { text: "Dewan Besar, Jalan Universiti, Skudai", parts: { details: "Dewan Besar, Jalan Universiti, Skudai", state: "Johor", city: "", postcode: "" } };

  it("saves an old address without a postcode unchanged when it is left alone", () => {
    const { errors, input } = validateEventForm(filled({ address: stored.parts, storedAddress: stored }), now);
    expect(errors).toEqual({});
    expect(input?.address).toBe("Dewan Besar, Jalan Universiti, Skudai");
  });

  it("asks for the city and postcode once the address is changed", () => {
    const { errors } = validateEventForm(filled({ address: { ...stored.parts, details: "Dewan Kecil" }, storedAddress: stored }), now);
    expect(Object.keys(errors).sort()).toEqual(["city", "postcode"]);
  });
});
