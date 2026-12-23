"use client";
import { useMemo, useState } from "react";
import Link from "next/link";
import { doc } from "firebase/firestore";
import { firebaseAuth, firestore } from "@/lib/firebase/client";
import { useRequireAdmin } from "@/lib/auth/session";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import { adminFromDoc } from "@/lib/data/admins";
import { accountError, changeOwnPassword, passwordProblem, renameSelf, requestEmailChange } from "@/lib/data/my-account";
import { ROLE_DESCRIPTIONS, ROLE_LABELS } from "@/lib/models/admin";
import { formatDate, formatDateTime } from "@/lib/utils/format";
import { Card } from "@/components/ui/card";
import { PageBody, PageHeader } from "@/components/ui/page-header";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";

const ROW = "grid gap-1 border-t px-6 py-4 sm:grid-cols-[220px_minmax(0,1fr)] sm:gap-6";
const FIELD = "grid gap-1.5 text-sm font-medium";

/** A settings page: full-width sections of label / value rows, actions in each row or the section's footer. */
export default function ProfilePage() {
  const admin = useRequireAdmin();
  const creatorRef = useMemo(() => (admin.createdBy ? doc(firestore, "admins", admin.createdBy) : null), [admin.createdBy]);
  const creator = useFirestoreDoc(creatorRef, (snap) => adminFromDoc(snap.id, snap.data()!));
  const meta = firebaseAuth.currentUser?.metadata;
  const lastSignIn = meta?.lastSignInTime ? new Date(meta.lastSignInTime).toISOString() : null;
  // The sign-in account's own date; older admin records were saved without one.
  const created = meta?.creationTime ? new Date(meta.creationTime).toISOString() : admin.createdAt.toISOString();

  return (
    <PageBody>
      <PageHeader title="My Profile" description="Your admin account and how you sign in." />

      <Card className="overflow-hidden">
        <div className="px-6 py-5">
          <h2 className="text-base font-semibold">Account</h2>
          <p className="text-sm text-muted-foreground">Your role is set by a super admin in Admin Management.</p>
        </div>
        <dl>
          <NameRow id={admin.id} name={admin.fullName} />
          <EmailRow admin={admin} />
          <div className={ROW}>
            <dt className="text-sm text-muted-foreground">Role</dt>
            <dd className="text-sm">
              <span className="font-medium">{ROLE_LABELS[admin.role]}</span>
              <span className="block text-muted-foreground">{ROLE_DESCRIPTIONS[admin.role]}</span>
            </dd>
          </div>
          <div className={ROW}>
            <dt className="text-sm text-muted-foreground">Account created</dt>
            <dd className="text-sm font-medium">
              {formatDate(created)}
              {admin.createdBy && admin.createdBy !== admin.id && <span className="font-normal text-muted-foreground"> by {creator.data?.fullName || "a super admin"}</span>}
            </dd>
          </div>
          <div className={ROW}>
            <dt className="text-sm text-muted-foreground">Last sign-in</dt>
            <dd className="text-sm font-medium">{lastSignIn ? formatDateTime(lastSignIn) : "—"}</dd>
          </div>
          <div className={ROW}>
            <dt className="text-sm text-muted-foreground">Activity</dt>
            <dd className="text-sm">
              <Link href={`/activity?actor=${admin.id}`} className="font-medium underline">View what I changed</Link>
              <span className="block text-muted-foreground">Every change you made in the console, from the activity log.</span>
            </dd>
          </div>
        </dl>
      </Card>

      <PasswordCard admin={admin} />
    </PageBody>
  );
}

function NameRow({ id, name }: { id: string; name: string }) {
  const [editing, setEditing] = useState(false);
  const [value, setValue] = useState(name);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [saved, setSaved] = useState(false);

  async function save(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      await renameSelf({ id, fullName: name }, value);
      setEditing(false);
      setSaved(true);
    } catch (err) {
      setError(accountError(err, "Could not save your name."));
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className={ROW}>
      <dt className="text-sm text-muted-foreground">Name</dt>
      <dd className="text-sm">
        {!editing ? (
          <div className="flex flex-wrap items-center justify-between gap-3">
            <span className="font-medium">{name || "—"}{saved && <span className="ml-2 font-normal text-ok">Saved</span>}</span>
            <Button variant="outline" size="sm" onClick={() => { setValue(name); setEditing(true); setSaved(false); }}>Change name</Button>
          </div>
        ) : (
          <form onSubmit={save} className="flex flex-wrap items-start gap-2">
            <Input aria-label="Full name" value={value} onChange={(e) => setValue(e.target.value)} autoFocus className="max-w-sm" maxLength={100} />
            <Button type="submit" disabled={busy}>{busy ? "Saving…" : "Save name"}</Button>
            <Button type="button" variant="outline" onClick={() => { setEditing(false); setError(null); }} disabled={busy}>Cancel</Button>
            {error && <p className="w-full text-sm text-destructive" role="alert">{error}</p>}
          </form>
        )}
      </dd>
    </div>
  );
}

function EmailRow({ admin }: { admin: { id: string; fullName: string; email: string } }) {
  const [editing, setEditing] = useState(false);
  const [email, setEmail] = useState("");
  const [current, setCurrent] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [sentTo, setSentTo] = useState<string | null>(null);

  async function send(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    try {
      await requestEmailChange(admin, current, email);
      setSentTo(email.trim());
      setEditing(false);
      setCurrent("");
    } catch (err) {
      setError(accountError(err, "Could not send the confirmation email."));
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className={ROW}>
      <dt className="text-sm text-muted-foreground">Email</dt>
      <dd className="text-sm">
        {!editing ? (
          <div className="flex flex-wrap items-center justify-between gap-3">
            <span className="font-medium">{admin.email}</span>
            <Button variant="outline" size="sm" onClick={() => { setEditing(true); setSentTo(null); }}>Change email</Button>
            {sentTo && (
              <p className="w-full text-sm text-ok" role="status">
                A confirmation link was sent to {sentTo}. Your email changes once you open it; until then you sign in with {admin.email}.
              </p>
            )}
          </div>
        ) : (
          <form onSubmit={send} className="grid max-w-sm gap-3">
            <label className={FIELD}>New email<Input type="email" value={email} onChange={(e) => setEmail(e.target.value)} autoComplete="email" autoFocus /></label>
            <label className={FIELD}>Current password<Input type="password" value={current} onChange={(e) => setCurrent(e.target.value)} autoComplete="current-password" /></label>
            <p className="text-xs text-muted-foreground">
              We send a link to the new address; the change happens only when you open it. Your current address gets a note with a link to undo it.
            </p>
            {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
            <div className="flex gap-2">
              <Button type="submit" disabled={busy || !email.trim() || !current}>{busy ? "Sending…" : "Send confirmation link"}</Button>
              <Button type="button" variant="outline" onClick={() => { setEditing(false); setError(null); setCurrent(""); }} disabled={busy}>Cancel</Button>
            </div>
          </form>
        )}
      </dd>
    </div>
  );
}

function PasswordCard({ admin }: { admin: { id: string; fullName: string } }) {
  const [current, setCurrent] = useState("");
  const [next, setNext] = useState("");
  const [again, setAgain] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [done, setDone] = useState(false);
  const problem = next ? passwordProblem(next) : null;
  const mismatch = again !== "" && again !== next;
  const ready = !!current && !!next && !problem && again === next && !busy;

  async function save(e: React.FormEvent) {
    e.preventDefault();
    setBusy(true);
    setError(null);
    setDone(false);
    try {
      await changeOwnPassword(admin, current, next);
      setDone(true);
      setCurrent(""); setNext(""); setAgain("");
    } catch (err) {
      setError(accountError(err, "Could not change your password."));
    } finally {
      setBusy(false);
    }
  }

  return (
    <Card className="overflow-hidden" id="password">
      <div className="px-6 py-5">
        <h2 className="text-base font-semibold">Password</h2>
        <p className="text-sm text-muted-foreground">Forgot your current password? Sign out and choose “Forgot password” on the sign-in page.</p>
      </div>
      <form onSubmit={save}>
        <div className="border-t px-6 py-5"><div className="grid max-w-md gap-4">
          <label className={FIELD}>Current password<Input type="password" value={current} onChange={(e) => setCurrent(e.target.value)} autoComplete="current-password" /></label>
          <label className={FIELD}>
            New password
            <Input type="password" value={next} onChange={(e) => setNext(e.target.value)} autoComplete="new-password" aria-invalid={!!problem} />
            <span className={problem ? "text-xs font-normal text-destructive" : "text-xs font-normal text-muted-foreground"}>
              {problem ?? "At least 8 characters, with a letter and a number."}
            </span>
          </label>
          <label className={FIELD}>
            New password again
            <Input type="password" value={again} onChange={(e) => setAgain(e.target.value)} autoComplete="new-password" aria-invalid={mismatch} />
            {mismatch && <span className="text-xs font-normal text-destructive">The two new passwords are not the same.</span>}
          </label>
          {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
          {done && <p className="text-sm text-ok" role="status">Password changed. Use the new one next time you sign in.</p>}
        </div></div>
        <div className="flex justify-end border-t bg-background px-6 py-3">
          <Button type="submit" disabled={!ready}>{busy ? "Changing…" : "Change password"}</Button>
        </div>
      </form>
    </Card>
  );
}
