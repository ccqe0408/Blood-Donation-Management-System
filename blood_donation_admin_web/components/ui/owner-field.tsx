"use client";
import { useMemo, useState } from "react";
import { collection } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { adminFromDoc } from "@/lib/data/admins";
import { setOwner, type Owned } from "@/lib/data/owners";
import { friendlyError } from "@/lib/utils/errors";

/** Who looks after an event or appeal, with a way to hand it to another admin. */
export function OwnerField({ item, canChange = true }: { item: Owned; canChange?: boolean }) {
  const adminsQuery = useMemo(() => collection(firestore, "admins"), []);
  const admins = useFirestoreQuery(adminsQuery, (d) => adminFromDoc(d.id, d.data()));
  const names = useMemo(() => new Map(admins.data.map((a) => [a.id, a.fullName || a.email])), [admins.data]);
  // Owners are console admins whose accounts are on; the current one stays listed even if not.
  const choices = admins.data
    .filter((a) => (a.active && a.role !== "staff") || a.id === item.ownerId)
    .sort((a, b) => a.fullName.localeCompare(b.fullName));
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function change(to: string) {
    setBusy(true);
    setError(null);
    try {
      await setOwner(item, to, names);
    } catch (err) {
      setError(friendlyError(err, "Could not hand it over."));
    } finally {
      setBusy(false);
    }
  }

  if (!canChange) return <span className="font-medium">{names.get(item.ownerId) ?? "—"}</span>;
  return (
    <span className="grid gap-1">
      <select
        aria-label="Owner"
        value={item.ownerId}
        disabled={busy || admins.loading}
        onChange={(e) => change(e.target.value)}
        className="h-8 max-w-[16rem] rounded-md border border-input bg-card px-2 text-sm"
      >
        {!item.ownerId && <option value="">No owner</option>}
        {choices.map((a) => <option key={a.id} value={a.id}>{a.fullName || a.email}{a.active ? "" : " (switched off)"}</option>)}
      </select>
      {error && <span className="text-xs text-destructive" role="alert">{error}</span>}
    </span>
  );
}
