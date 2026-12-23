"use client";
import { useState } from "react";
import { invitePending, roleChangeEffect, type AdminRecord } from "@/lib/data/admins";
import { ROLE_DESCRIPTIONS, ROLE_LABELS, type AdminRole } from "@/lib/models/admin";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { friendlyError } from "@/lib/utils/errors";
import { useCooldown } from "@/lib/hooks/use-cooldown";
import { ErrorSummary, FieldError, focusFirstError, invalidClass, type FieldErrors } from "@/components/ui/form-errors";
import { RoleTable } from "@/components/admins/role-table";

interface EditAdminDialogProps {
  /** Render with key={admin.id} so the form starts from each admin's values. */
  admin: AdminRecord | null;
  onSave: (data: { fullName: string; role: AdminRole }) => Promise<void>;
  /** A password reset, or the invitation again for someone who has not set a password yet. */
  onSendEmail: (admin: AdminRecord) => Promise<void>;
  onCancel: () => void;
}

export function EditAdminDialog({ admin, onSave, onSendEmail, onCancel }: EditAdminDialogProps) {
  const [fullName, setFullName] = useState(admin?.fullName ?? "");
  const [role, setRole] = useState<AdminRole>(admin?.role ?? "admin");
  const [error, setError] = useState<string | null>(null);
  const [fieldErrors, setFieldErrors] = useState<FieldErrors>({});
  const [notice, setNotice] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  // A role change is confirmed before it is saved, saying what it means.
  const [confirming, setConfirming] = useState(false);

  const cooldown = useCooldown(`reset:${(admin?.email ?? "").toLowerCase()}`);

  if (!admin) return null;
  const pending = invitePending(admin);
  const roleChanged = role !== admin.role;

  async function save() {
    setBusy(true);
    try {
      await onSave({ fullName: fullName.trim(), role });
    } catch (err) {
      setError(friendlyError(err, "Could not save."));
      setConfirming(false);
      setBusy(false);
    }
  }

  function submit() {
    const found: FieldErrors = fullName.trim() ? {} : { fullName: "Enter the admin's full name." };
    setFieldErrors(found);
    setError(null);
    if (found.fullName) return focusFirstError(found, ["fullName"], { fullName: "edit-name" });
    if (roleChanged) setConfirming(true);
    else void save();
  }

  async function sendEmail() {
    setError(null);
    try {
      await onSendEmail(admin!);
      cooldown.start();
      setNotice(pending ? `Invitation sent again to ${admin!.email}.` : `Password reset email sent to ${admin!.email}.`);
    } catch (err) {
      setError(friendlyError(err, "Could not send the email."));
    }
  }

  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/50 p-4" role="dialog" aria-modal="true" aria-label="Edit admin">
      <div className="max-h-[90vh] w-full max-w-lg space-y-4 overflow-y-auto rounded-xl border bg-card p-6 shadow-lg">
        {confirming ? (
          <>
            <h2 className="text-lg font-semibold">Change {admin.fullName}&apos;s role?</h2>
            <p className="text-sm">
              {ROLE_LABELS[admin.role]} → <span className="font-semibold">{ROLE_LABELS[role]}</span>
            </p>
            <p className="text-sm text-muted-foreground">{roleChangeEffect(admin.fullName, admin.role, role)} The change is in the activity log.</p>
            {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
            <div className="flex justify-end gap-2">
              <Button variant="outline" onClick={() => setConfirming(false)} disabled={busy}>Go back</Button>
              <Button onClick={save} disabled={busy}>{busy ? "Saving…" : "Change role"}</Button>
            </div>
          </>
        ) : (
          <>
            <h2 className="text-lg font-semibold">Edit admin</h2>
            <ErrorSummary errors={fieldErrors} />
            <div className="space-y-2">
              <Label htmlFor="edit-name">Full Name</Label>
              <Input id="edit-name" aria-invalid={!!fieldErrors.fullName} className={invalidClass(fieldErrors.fullName)} value={fullName} onChange={(e) => { setFullName(e.target.value); setFieldErrors({}); }} />
              <FieldError message={fieldErrors.fullName} />
            </div>
            <div className="space-y-2">
              <Label htmlFor="edit-email">Email</Label>
              {/* Another account's login email can only be changed with the Admin SDK;
                  each admin changes their own in My Profile. */}
              <Input id="edit-email" type="email" value={admin.email} disabled />
              <p className="text-xs text-muted-foreground">Each admin changes their own email in My Profile. For a new person, invite a new account instead.</p>
            </div>
            <div className="space-y-2">
              <Label htmlFor="edit-role">Role</Label>
              <select
                id="edit-role"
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
            <button type="button" className="text-sm underline disabled:text-muted-foreground disabled:no-underline" onClick={sendEmail} disabled={cooldown.left > 0}>
              {cooldown.left > 0
                ? `Send again in ${cooldown.left}s`
                : pending ? "Send the invitation again" : "Send password reset email"}
            </button>
            {notice && <p className="text-sm text-ok">{notice}</p>}
            {error && <p className="text-sm text-destructive" role="alert">{error}</p>}
            <div className="flex justify-end gap-2">
              <Button variant="outline" onClick={onCancel} disabled={busy}>Cancel</Button>
              <Button onClick={submit} disabled={busy}>{busy ? "Saving…" : "Save"}</Button>
            </div>
          </>
        )}
      </div>
    </div>
  );
}
