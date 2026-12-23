/** Great-circle distance in kilometres. */
export function distanceKm(a: { lat: number; lng: number }, b: { lat: number; lng: number }): number {
  const rad = (d: number) => (d * Math.PI) / 180;
  const dLat = rad(b.lat - a.lat);
  const dLng = rad(b.lng - a.lng);
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(rad(a.lat)) * Math.cos(rad(b.lat)) * Math.sin(dLng / 2) ** 2;
  return 2 * 6371 * Math.asin(Math.sqrt(h));
}

/**
 * Whether a donor's saved location is within `radiusKm` of `at`. A donor who
 * never shared a location is counted as near, since their distance is unknown.
 */
export function isNearby(location: unknown, at: { lat: number; lng: number }, radiusKm: number): boolean {
  const loc = location as { latitude?: unknown; longitude?: unknown } | null | undefined;
  if (!loc || typeof loc.latitude !== "number" || typeof loc.longitude !== "number") return true;
  return distanceKm(at, { lat: loc.latitude, lng: loc.longitude }) <= radiusKm;
}
