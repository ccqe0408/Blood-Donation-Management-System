"use client";
import { useState } from "react";
import { ROLE_DESCRIPTIONS, type AdminRole } from "@/lib/models/admin";
import { domainProblem } from "@/lib/data/admins";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { friendlyError } from "@/lib/utils/errors";
import { ErrorSummary, FieldError, focusFirstError, invalidClass, type FieldErrors } from "@/components/ui/form-errors";
import { RoleTable } from "@/components/admins/role-table";

/** Everything wrong with a new admin's details at once. */
export function newAdminErrors(v: { fullName: string; email: string }, domain = ""): FieldErrors {
  const errors: FieldErrors = {};
  if (!v.fullName.trim()) errors.fullName = "Enter the admin's full name.";
  if (!v.email.trim()) errors.email = "Enter the email they will sign in with.";
  else if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v.email.trim())) errors.email = "Enter a valid email address, e.g. name@hospital.gov.my.";
  else {
    const problem = domainProblem(v.email, domain);
    if (problem) errors.email = problem;
  }
  return errors;
}

interface CreateAdminDialogProps {
  open: boolean;
  /** When set, only emails at this domain can be added. */
  domain?: string;
  onCreate: (data: { fullName: string; email: string; role: AdminRole }) => Promise<void>;
  onCancel: () => void;
}

/**
 * Adds an admin by invitation: name, email and role only. They get an email to
 * set their own password, so no one else ever knows it.
 */
export function CreateAdminDialog({ open, domain = "", onCreate, onCancel }: CreateAdminDialogProps) {
  const [fullName, setFullName] = useState("");
  const [email, setEmail] = useState("");
  const [role, setRole] = useState<AdminRole>("admin");
  const [error, setError] = useState<string | null>(null);
  const [fieldErrors, setFieldErrors] = useState<FieldErrors>({});
  const clear = (key: string) => setFieldErrors((e) => { if (!e[key]) return e; const next = { ...e }; delete next[key]; return next; });
  const [busy, setBusy] = useState(false);

  if (!open) return null;

  async function submit() {
    const found = newAdminErrors({ fullName, email }, domain);
    setFieldErrors(found);
    setError(null);
    if (Object.keys(found).length > 0) {
      focusFirstError(found, ["fullName", "email"], { fullName: "create-name", email: "create-email" });
      return;
    }
    setBusy(true);
    try {
      await onCreate({ fullName: fullName.trim(), email: email.trim(), role });
    } catch (err) {
      setError(friendlyError(err, "Could not add the admin."));
      setBusy(false);
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4" role="dialog" aria-modal="true" aria-label="Invite admin">
      <div className="max-h-[90vh] w-full max-w-lg space-y-4 overflow-y-auto rounded-xl border bg-card p-6 shadow-lg">
        <div>
          <h2 className="text-lg font-semibold">Invite admin</h2>
          <p className="mt-1 text-sm text-muted-foreground">They get an email to set their own password. You never see or type it.</p>
        </div>
        <ErrorSummary errors={fieldErrors} />
        <div className="space-y-2">
          <Label htmlFor="create-name">Full Name</Label>
          <Input id="create-name" aria-invalid={!!fieldErrors.fullName} className={invalidClass(fieldErrors.fullName)} value={fullName} onChange={(e) => { setFullName(e.target.value); clear("fullName"); }} />
          <FieldError message={fieldErrors.fullName} />
        </div>
        <div className="space-y-2">
          <Label htmlFor="create-email">Email</Label>
          <Input id="create-email" type="email" placeholder={domain ? `name@${domain}` : "name@example.com"} aria-invalid={!!fieldErrors.email} className={invalidClass(fieldErrors.email)} value={email} onChange={(e) => { setEmail(e.target.value); clear("email"); }} />
          <FieldError message={fieldErrors.email} />
        </div>
        <div className="space-y-2">
          <Label htmlFor="create-role">Role</Label>
          <select
            id="create-role"
            className="flex h-9 w-full rounded-md border border-input bg-transparent px-3 py-1 text-sm shadow-sm"
            value={role}
            onChange={(e) => setRole(e.target.value as AdminRole)}
          >
            <option value="admin">Admin</option>
            <option value="super_admin">Super admin</option>
            <option value="staff">Staff (on-site, admin app only)</option>
          </select>
          <p className="text-xs text-muted-foreground">{ROLE_DESCRIPTIONS[role]}</p>
        </div>
        <details className="rounded-lg border">
          <summary className="cursor-pointer px-3 py-2 text-sm font-medium">What each role can do</summary>
          <RoleTable compact highlight={role} />
        </details>
        {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
        <div className="flex justify-end gap-2">
          <Button variant="outline" onClick={onCancel} disabled={busy}>Cancel</Button>
          <Button onClick={submit} disabled={busy}>{busy ? "Sending…" : "Send invitation"}</Button>
        </div>
      </div>
    </div>
  );
}
