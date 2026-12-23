import data from "@/lib/data/malaysia-postcodes.json";
import { MALAYSIAN_STATES, inferState } from "@/lib/utils/malaysian-states";
import { tidySpaces } from "@/lib/utils/text";

/** Postcodes by city, by state (source and licence: malaysia-postcodes.LICENSE.txt). */
const POSTCODES = data as Record<string, Record<string, string[]>>;

/** An address as the forms hold it: the street part typed, the rest picked. */
export interface AddressParts {
  /** No / Lot, Jalan, Taman: everything before the postcode. */
  details: string;
  state: string;
  city: string;
  postcode: string;
}

export const EMPTY_ADDRESS: AddressParts = { details: "", state: "", city: "", postcode: "" };

/** The cities of a state, A to Z. */
export function citiesOf(state: string): string[] {
  return Object.keys(POSTCODES[state] ?? {});
}

/** The postcodes of a city in a state. */
export function postcodesOf(state: string, city: string): string[] {
  return POSTCODES[state]?.[city] ?? [];
}

/** Every state and city a postcode is used in (a few belong to two towns). */
export function placesOfPostcode(postcode: string): { state: string; city: string }[] {
  const found: { state: string; city: string }[] = [];
  for (const state of MALAYSIAN_STATES) {
    for (const [city, codes] of Object.entries(POSTCODES[state] ?? {})) {
      if (codes.includes(postcode)) found.push({ state, city });
    }
  }
  return found;
}

/** The address as stored and shown: "No 20, Jalan Megah 22, Taman Megah, 81300 Skudai, Johor". */
export function formatAddress(p: AddressParts): string {
  const details = tidySpaces(p.details).replace(/^[,\s]+|[,\s]+$/g, "");
  const town = [p.postcode, p.city].filter(Boolean).join(" ");
  return [details, town, p.state].filter(Boolean).join(", ");
}

export function sameAddress(a: AddressParts, b: AddressParts): boolean {
  return tidySpaces(a.details) === tidySpaces(b.details) && a.state === b.state && a.city === b.city && a.postcode === b.postcode;
}

const escape = (s: string) => s.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

/**
 * Splits an address typed in one line (older events and appeals, or a place
 * found by search) into its parts, using its postcode. Without a known
 * postcode the whole text stays as the details and only the state is guessed.
 */
export function parseAddress(text: string): AddressParts {
  const clean = tidySpaces(text);
  for (const m of clean.matchAll(/(?<!\d)\d{5}(?!\d)/g)) {
    const places = placesOfPostcode(m[0]);
    if (places.length === 0) continue;
    const lower = clean.toLowerCase();
    const place = places.find((p) => lower.includes(p.city.toLowerCase())) ?? places[0];
    let details = clean.replace(m[0], " ");
    for (const word of [place.city, place.state, "Malaysia", "Wilayah Persekutuan"]) {
      details = details.replace(new RegExp(`(^|[,\\s])${escape(word)}(?=[,\\s]|$)`, "gi"), "$1");
    }
    details = details.replace(/\s*,\s*(,\s*)+/g, ", ").replace(/\s+/g, " ").replace(/^[,\s]+|[,\s]+$/g, "");
    return { details, state: place.state, city: place.city, postcode: m[0] };
  }
  return { ...EMPTY_ADDRESS, details: clean, state: inferState(clean) ?? "" };
}

/** What is missing from an address, by part. */
export function addressErrors(p: AddressParts): Partial<Record<"details" | "state" | "city" | "postcode", string>> {
  const errors: Partial<Record<"details" | "state" | "city" | "postcode", string>> = {};
  if (!p.details.trim()) errors.details = "Enter the unit, street and area, e.g. No 20, Jalan Megah 22, Taman Megah.";
  if (!p.state) errors.state = "Choose the state.";
  if (!p.city) errors.city = p.state ? "Choose the city." : "Choose the state first, then the city.";
  if (!p.postcode) errors.postcode = p.city ? "Choose the postcode." : "Choose the city first, then the postcode.";
  return errors;
}

/** The form's address for a stored one: its saved parts, or the parts read from its text. */
export function storedAddressValues(text: string, saved: { state?: string; city?: string; postcode?: string }) {
  const parts: AddressParts = saved.state && saved.city && saved.postcode
    ? { ...parseAddress(text), state: saved.state, city: saved.city, postcode: saved.postcode }
    : parseAddress(text);
  return { address: parts, storedAddress: { text, parts } };
}

/** Address errors under the form field names the address fields report them by. */
export function addressFieldErrors(p: AddressParts): Record<string, string> {
  const e = addressErrors(p);
  const out: Record<string, string> = {};
  if (e.details) out.addressDetails = e.details;
  if (e.state) out.state = e.state;
  if (e.city) out.city = e.city;
  if (e.postcode) out.postcode = e.postcode;
  return out;
}
