import type { DocumentData } from "firebase/firestore";

/** A record an admin cancelled was a mistake, not a donation. */
export function countsTowardTotals(data: DocumentData): boolean {
  return data.status !== "cancelled";
}
