import { doc } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { saveLogged } from "./audit-log";

/**
 * Each event and appeal has an owner: the admin who looks after it. It starts
 * as whoever created it and can be handed to another admin. This is not a
 * permission (every admin can still help with anything); it says whose it is,
 * so "Mine" lists and hand-overs before an account is switched off work.
 */
export interface Owned {
  /** A report is a donor's unanswered report about a donation record. */
  kind: "event" | "appeal" | "report";
  id: string;
  label: string;
  ownerId: string;
}

const PATH = { event: "events", appeal: "emergencyAppeals", report: "donationReports" } as const;
const ACTION = { event: "event.reassign", appeal: "appeal.reassign", report: "report.reassign" } as const;

/** _ownerId keeps the id, for restoring; the activity log shows the names. */
export async function setOwner(item: Owned, to: string, names: Map<string, string>, restoredFrom?: string): Promise<void> {
  if (item.ownerId === to) return;
  await saveLogged(doc(firestore, PATH[item.kind], item.id), item.kind === "report" ? { assignedTo: to } : { ownerId: to }, {
    action: ACTION[item.kind], targetType: item.kind === "report" ? "donation" : item.kind, targetId: item.id, targetLabel: item.label,
    before: { owner: names.get(item.ownerId) ?? item.ownerId, _ownerId: item.ownerId },
    after: { owner: names.get(to) ?? to, _ownerId: to, ...(restoredFrom ? { _restoredFrom: restoredFrom } : {}) },
    reason: restoredFrom ? "Restored the earlier owner" : null,
  });
}

/** Hands everything in [items] to [to], one by one; returns how many moved. */
export async function transferAll(items: Owned[], to: string, names: Map<string, string>): Promise<number> {
  let moved = 0;
  for (const item of items) {
    await setOwner(item, to, names);
    moved++;
  }
  return moved;
}
