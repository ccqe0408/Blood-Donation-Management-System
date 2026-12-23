import type { DocumentData } from "firebase/firestore";
import { toIso } from "./convert";

/** A donor arriving at an event, booked or walk-in (admin app: CheckInModel). One per donor per event. */
export interface CheckIn {
  userId: string;
  eventId: string;
  checkedInAt: string | null;
  booked: boolean;
}

export function checkInFromDoc(data: DocumentData): CheckIn {
  return { userId: data.userId ?? "", eventId: data.eventId ?? "", checkedInAt: toIso(data.checkedInAt), booked: data.booked === true };
}

/** Where a donor stands at the event. */
export type OnSiteState = "donated" | "deferred" | "waiting" | "not_arrived";

export interface OnSiteSummary {
  booked: number;
  arrived: number;
  donated: number;
  deferred: number;
  /** Booked donors who have not arrived; once the event is over, the no-shows. */
  notArrived: number;
  /** Donors checked in with no donation or deferral yet, first come first. */
  waitingUserIds: string[];
  stateOf: (userId: string) => OnSiteState;
}

/**
 * Who booked, who arrived, and of those who gave blood, who was deferred and
 * who is still waiting - the same counts as the admin app's OnSiteSummary.
 * `donatedUserIds` holds only records that count (not cancelled) and
 * `deferredUserIds` only deferrals that are not cancelled.
 */
export function onSiteSummary(args: {
  bookedUserIds: Set<string>;
  checkIns: Omit<CheckIn, "eventId">[];
  donatedUserIds: Set<string>;
  deferredUserIds: Set<string>;
}): OnSiteSummary {
  const { bookedUserIds, donatedUserIds, deferredUserIds } = args;
  const ordered = [...args.checkIns].sort((a, b) => (a.checkedInAt ?? "").localeCompare(b.checkedInAt ?? ""));
  // A donation or deferral recorded without a check-in still means they came.
  const arrived = new Set([...ordered.map((c) => c.userId), ...donatedUserIds, ...deferredUserIds]);
  const stateOf = (userId: string): OnSiteState =>
    donatedUserIds.has(userId) ? "donated"
      : deferredUserIds.has(userId) ? "deferred"
        : arrived.has(userId) ? "waiting"
          : "not_arrived";
  return {
    booked: bookedUserIds.size,
    arrived: arrived.size,
    donated: donatedUserIds.size,
    deferred: [...deferredUserIds].filter((id) => !donatedUserIds.has(id)).length,
    notArrived: [...bookedUserIds].filter((id) => !arrived.has(id)).length,
    waitingUserIds: ordered.map((c) => c.userId).filter((id) => !donatedUserIds.has(id) && !deferredUserIds.has(id)),
    stateOf,
  };
}
