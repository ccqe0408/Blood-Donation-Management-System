import {
  Timestamp, collection, doc, getDocs, query, serverTimestamp, where, type DocumentData, type Transaction,
} from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { toIso } from "./convert";
import { calculateNextEligible } from "./donations";

/**
 * What keeps a person from giving blood, held against their IC or passport
 * (donorLimits/{identityId}) rather than their account, so deleting the
 * account and registering again does not clear it. Every change to a donation,
 * a deferral or an account being switched off keeps it up to date, here and in
 * the admin app (donor_limit.dart). See docs/shared-contract.md.
 */
export interface DonorLimit {
  /** ISO date of the first day they may give again, or null. */
  earliestDate: string | null;
  permanent: boolean;
  /** The blood bank switched this person off. */
  deactivated: boolean;
}

export function limitFromDoc(data: DocumentData | undefined): DonorLimit {
  return {
    earliestDate: toIso(data?.earliestDate),
    permanent: data?.permanent === true,
    deactivated: data?.deactivated === true,
  };
}

/** The register id of a donor's IC or passport (raw users data), as in firestore.rules; null without a number. */
export function identityId(user: DocumentData): string | null {
  const number = typeof user.icPassport === "string" ? user.icPassport : "";
  if (!number) return null;
  return user.idType === "passport" ? `passport_${user.passportCountry ?? ""}_${number.toUpperCase()}` : `ic_${number}`;
}

/** Whether the limit keeps the person from giving blood on [now]; the day it ends is free. */
export function limitBlocks(limit: Pick<DonorLimit, "earliestDate" | "permanent">, now: Date = new Date()): boolean {
  if (limit.permanent) return true;
  if (!limit.earliestDate) return false;
  const from = new Date(limit.earliestDate);
  return now < new Date(from.getFullYear(), from.getMonth(), from.getDate());
}

type Stamp = { toDate(): Date };
/** Dates stay as stored, so the same moment is compared and written back whole. */
interface Held { earliest: Stamp | null; permanent: boolean }

const time = (s: Stamp) => s.toDate().getTime();
const later = (a: Stamp | null, b: Stamp | null) => (!a ? b : !b || time(a) >= time(b) ? a : b);
const isStamp = (v: unknown): v is Stamp => !!v && typeof (v as Stamp).toDate === "function";

/** One account's donations and deferrals (raw data by id). */
export interface DonorEntries {
  donations: Map<string, DocumentData>;
  deferrals: Map<string, DocumentData>;
}

/** What an account's entries add up to; cancelled ones were mistakes and do not count. */
export function heldBy(entries: DonorEntries): Held {
  let earliest: Stamp | null = null;
  let permanent = false;
  for (const d of entries.donations.values()) {
    if (d.status === "cancelled") continue;
    if (isStamp(d.nextEligibleDate)) earliest = later(earliest, d.nextEligibleDate);
    else if (isStamp(d.donationDate)) {
      earliest = later(earliest, Timestamp.fromDate(calculateNextEligible(d.donationDate.toDate(), d.donationType === "component" ? "component" : "whole_blood")));
    }
  }
  for (const d of entries.deferrals.values()) {
    if (d.status !== "active") continue;
    if (isStamp(d.deferredUntil)) earliest = later(earliest, d.deferredUntil);
    else permanent = true;
  }
  return { earliest, permanent };
}

/**
 * The stored limit after the account's entries went from [before] to [after].
 * Part of it may come from an account since deleted, whose entries cannot be
 * seen here. So it is only eased where this account was what set it;
 * otherwise the stricter of the two stays.
 */
export function nextHeld(stored: Held, before: Held, after: Held): Held {
  const ours = !stored.earliest || (!!before.earliest && time(stored.earliest) === time(before.earliest));
  return {
    earliest: ours ? after.earliest : later(stored.earliest, after.earliest),
    permanent: after.permanent || (stored.permanent && !before.permanent),
  };
}

/** Every donation and deferral of one account, read before a transaction: a transaction cannot run queries. */
export async function loadEntries(userId: string): Promise<DonorEntries> {
  const of = (name: string) => getDocs(query(collection(firestore, name), where("userId", "==", userId)));
  const [donations, deferrals] = await Promise.all([of("donationRecords"), of("deferrals")]);
  return {
    donations: new Map(donations.docs.map((d) => [d.id, d.data()])),
    deferrals: new Map(deferrals.docs.map((d) => [d.id, d.data()])),
  };
}

/**
 * Reads the donor's limit inside [tx] and returns the write that brings it in
 * line: with a donation or deferral changing as [change] says, and, when given,
 * with the person switched off or on. All of a transaction's reads come before
 * its writes, hence the two steps. A donor who has deleted their account has
 * no IC here to hold a limit against.
 */
export async function prepareLimit(
  tx: Transaction,
  userId: string,
  entries: DonorEntries,
  adminId: string,
  { change, deactivated }: {
    change?: { kind: keyof DonorEntries; id: string; fields: DocumentData };
    deactivated?: boolean;
  },
): Promise<() => void> {
  if (!userId) return () => {};
  const user = await tx.get(doc(firestore, "users", userId));
  const id = user.exists() ? identityId(user.data()) : null;
  if (!id) return () => {};
  const ref = doc(firestore, "donorLimits", id);
  const snap = await tx.get(ref);
  const stored = snap.exists() ? snap.data() : undefined;
  const before = heldBy(entries);
  let after = before;
  if (change) {
    const changed = new Map(entries[change.kind]);
    changed.set(change.id, { ...changed.get(change.id), ...change.fields });
    after = heldBy({ ...entries, [change.kind]: changed });
  }
  const next = nextHeld({ earliest: isStamp(stored?.earliestDate) ? stored.earliestDate : null, permanent: stored?.permanent === true }, before, after);
  return () => {
    tx.set(ref, {
      earliestDate: next.earliest,
      permanent: next.permanent,
      deactivated: deactivated ?? stored?.deactivated === true,
      updatedAt: serverTimestamp(),
      updatedBy: adminId,
    });
  };
}

/** Every stored limit by its register id, for leaving people out of notices. */
export async function loadLimits(): Promise<Map<string, DonorLimit>> {
  const snap = await getDocs(collection(firestore, "donorLimits"));
  return new Map(snap.docs.map((d) => [d.id, limitFromDoc(d.data())]));
}

/** The limit that applies to a donor (raw users data), if any is stored. */
export function limitOf(user: DocumentData, limits: Map<string, DonorLimit>): DonorLimit | null {
  const id = identityId(user);
  return (id && limits.get(id)) || null;
}
