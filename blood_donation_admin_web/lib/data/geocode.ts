/** A place found by address search. */
export interface PlaceResult {
  label: string;
  lat: number;
  lng: number;
}

const ENDPOINT = "https://nominatim.openstreetmap.org/search";

/**
 * Looks an address up with OpenStreetMap's free search, limited to Malaysia.
 * Its usage policy allows about one request a second, so this runs only when
 * the admin presses Search, never on each keystroke.
 */
export async function searchPlaces(text: string, fetchFn: typeof fetch = fetch): Promise<PlaceResult[]> {
  const q = text.trim();
  if (!q) return [];
  const url = `${ENDPOINT}?${new URLSearchParams({ q, format: "jsonv2", countrycodes: "my", limit: "5" })}`;
  const res = await fetchFn(url, { headers: { Accept: "application/json" } });
  if (!res.ok) throw new Error(`Address search failed (${res.status}).`);
  const rows = (await res.json()) as { display_name?: string; lat?: string; lon?: string }[];
  return rows
    .map((r) => ({ label: r.display_name ?? "", lat: Number(r.lat), lng: Number(r.lon) }))
    .filter((p) => p.label && Number.isFinite(p.lat) && Number.isFinite(p.lng));
}
