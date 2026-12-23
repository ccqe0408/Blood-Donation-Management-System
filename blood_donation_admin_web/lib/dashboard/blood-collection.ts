// How much of each blood type was collected recently, against a target per
// type - the same figures as the admin app (lib/models/blood_collection.dart).
// This is collection, not stock: the system does not track blood issued or
// discarded. The window is the shelf life of red cells, so the figure does not
// drop to zero on the 1st of each month.

export const COLLECTION_WINDOW_DAYS = 35;

/**
 * Target per window, in ml, set roughly by each type's share of the Malaysian
 * population (O and B most common, Rh-negative under 1%), with at least one
 * 450 ml bag for every type.
 */
export const COLLECTION_TARGET_ML: Record<string, number> = {
  "O+": 9000, "B+": 7200, "A+": 6300, "AB+": 1800,
  "O-": 900, "A-": 450, "B-": 450, "AB-": 450,
};

export type CollectionLevel = "Low" | "Medium" | "Sufficient";

/** The first day counted: today and the 34 days before it. */
export function collectionWindowStart(now: Date = new Date()): Date {
  return new Date(now.getFullYear(), now.getMonth(), now.getDate() - (COLLECTION_WINDOW_DAYS - 1));
}

/** Share of the type's target collected, 0 to 100. */
export function collectionPercent(type: string, ml: number): number {
  return Math.min(100, Math.max(0, (ml / (COLLECTION_TARGET_ML[type] ?? 1)) * 100));
}

export function collectionLevel(type: string, ml: number): CollectionLevel {
  return levelForPercent(collectionPercent(type, ml));
}

/** The level for a share reached, 0 to 100: Low up to 40%, Medium up to 70%, Sufficient above. Also used for an appeal's units. */
export function levelForPercent(pct: number): CollectionLevel {
  if (pct <= 40) return "Low";
  if (pct <= 70) return "Medium";
  return "Sufficient";
}

export function collectionLevelColor(level: CollectionLevel): string {
  // DESIGN.md: crimson only where blood is short; amber and green are the status dots.
  if (level === "Low") return "#C8173A";
  if (level === "Medium") return "#A35A00";
  return "#16794A";
}
