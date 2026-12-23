import { deleteApp, initializeApp } from "firebase/app";
import { createUserWithEmailAndPassword, getAuth, sendPasswordResetEmail, signOut } from "firebase/auth";
import { doc, serverTimestamp, type DocumentData } from "firebase/firestore";
import { firebaseApp, firebaseAuth, firestore } from "@/lib/firebase/client";
import { ROLE_LABELS, type AdminRole } from "@/lib/models/admin";
import { toIso } from "./convert";
import { recordActivity, saveLogged } from "./audit-log";

export interface AdminRecord {
  id: string;
  fullName: string;
  email: string;
  role: AdminRole;
  active: boolean;
  createdBy?: string | null;
  createdAt?: string | null;
  /** Last sign-in to the console (or the admin app, once it records one). */
  lastLoginAt?: string | null;
  /** When the "set your password" email was last sent; null for accounts made with a password. */
  invitedAt?: string | null;
  deactivatedAt?: string | null;
  deactivatedBy?: string | null;
  deactivationReason?: string | null;
}

export function adminFromDoc(id: string, data: DocumentData): AdminRecord {
  return {
    id,
    fullName: data.fullName ?? "",
    email: data.email ?? "",
    role: data.role === "super_admin" || data.role === "staff" ? data.role : "admin",
    active: data.active ?? true,
    createdBy: data.createdBy ?? null,
    createdAt: toIso(data.createdAt),
    lastLoginAt: toIso(data.lastLoginAt),
    invitedAt: toIso(data.invitedAt),
    deactivatedAt: toIso(data.deactivatedAt),
    deactivatedBy: data.deactivatedBy ?? null,
    deactivationReason: data.deactivationReason || null,
  };
}

export function sortedAdmins(admins: AdminRecord[]): AdminRecord[] {
  // Super admins first, then admins, then on-site staff; by name within each.
  const rank = { super_admin: 0, admin: 1, staff: 2 } as const;
  return [...admins].sort((a, b) => rank[a.role] - rank[b.role] || a.fullName.localeCompare(b.fullName));
}

/** Invited but has never signed in, so has not set a password yet. */
export function invitePending(a: Pick<AdminRecord, "invitedAt" | "lastLoginAt">): boolean {
  return !!a.invitedAt && !a.lastLoginAt;
}

export const IDLE_DAYS = 90;

/** Sign-ins are recorded from this day on; before it, no record does not mean unused. */
export const SIGN_INS_RECORDED_FROM = "2026-12-18T00:00:00+08:00";

/**
 * An active account with no sign-in for 90 days (and not just invited): worth
 * switching off. An account older than the sign-in record counts from the day
 * recording began.
 */
export function longUnused(a: Pick<AdminRecord, "active" | "lastLoginAt" | "createdAt" | "invitedAt">, now: Date = new Date()): boolean {
  if (!a.active) return false;
  if (!a.lastLoginAt && a.invitedAt) return false;
  const since = a.lastLoginAt ?? [a.createdAt ?? SIGN_INS_RECORDED_FROM, SIGN_INS_RECORDED_FROM].sort().pop()!;
  return now.getTime() - new Date(since).getTime() > IDLE_DAYS * 24 * 60 * 60 * 1000;
}

/** Active super admins; the page asks for a second when there is only one. */
export function activeSuperAdmins(admins: AdminRecord[]): number {
  return admins.filter((a) => a.active && a.role === "super_admin").length;
}

/** A password no one knows or types; the new admin sets their own from the invitation email. */
export function randomPassword(): string {
  const bytes = new Uint8Array(24);
  crypto.getRandomValues(bytes);
  // Letters and digits, so it always meets the password rules.
  return "Aa1" + Array.from(bytes, (b) => "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789"[b % 57]).join("");
}

const inviteSettings = () =>
  typeof window === "undefined" ? undefined : { url: `${window.location.origin}/login` };

/**
 * Adds an admin by invitation: the super admin gives only the name, email and
 * role. Creating a login with the default app would sign the super admin in
 * as the new account, so (without a Cloud Function) a throwaway second app
 * makes it, with a random password nobody sees; then the admin record is
 * saved and a "set your password" email goes out. If saving the record fails,
 * the new login is removed again, so the same email can simply be tried again.
 */
export async function createAdminAccount(
  input: { fullName: string; email: string; role: AdminRole },
  createdBy: string,
): Promise<void> {
  const email = input.email.trim().toLowerCase();
  const secondary = initializeApp(firebaseApp.options, `adminCreator-${Date.now()}`);
  try {
    const secondaryAuth = getAuth(secondary);
    const cred = await createUserWithEmailAndPassword(secondaryAuth, email, randomPassword());
    try {
      await saveLogged(doc(firestore, "admins", cred.user.uid), {
        fullName: input.fullName,
        email,
        role: input.role,
        createdBy,
        createdAt: serverTimestamp(),
        invitedAt: serverTimestamp(),
        active: true,
      }, {
        action: "admin.create", targetType: "admin", targetId: cred.user.uid, targetLabel: input.fullName,
        after: { email, role: input.role, invited: true },
      }, "set");
    } catch (err) {
      // Undo the half-made account so "email already in use" does not block a retry.
      await cred.user.delete().catch(() => {});
      throw err;
    }
    await signOut(secondaryAuth);
    await sendPasswordResetEmail(firebaseAuth, email, inviteSettings());
  } finally {
    await deleteApp(secondary);
  }
}

/** Sends the "set your password" email again to someone who has not set one yet. */
export async function resendInvite(admin: Pick<AdminRecord, "id" | "fullName" | "email">): Promise<void> {
  await sendPasswordResetEmail(firebaseAuth, admin.email, inviteSettings());
  await saveLogged(doc(firestore, "admins", admin.id), { invitedAt: serverTimestamp() }, {
    action: "admin.password_reset_sent", targetType: "admin", targetId: admin.id, targetLabel: admin.fullName, after: { kind: "invitation", to: admin.email },
  });
}

/** What changing a role does, for the confirmation before saving. */
export function roleChangeEffect(name: string, from: AdminRole, to: AdminRole): string {
  if (to === "staff") return `${name} will no longer be able to sign in to the web console. They can use the admin app on site only.`;
  if (from === "super_admin") return `${name} will no longer be able to manage admin accounts or see the activity log.`;
  if (to === "super_admin") return `${name} will be able to add admins, change roles, switch accounts off and see the activity log.`;
  if (from === "staff") return `${name} will be able to sign in to the web console and manage events, appeals, donors and records.`;
  return `${name}'s role changes from ${ROLE_LABELS[from]} to ${ROLE_LABELS[to]}.`;
}

/**
 * The login email belongs to Firebase Auth; only the name and role change
 * here, in one write with one log entry (a role change, if the role changed).
 * `restoredFrom` is the log entry being undone, when this is a restore.
 */
export async function updateAdmin(
  before: Pick<AdminRecord, "id" | "fullName" | "role">, changes: { fullName: string; role: AdminRole }, restoredFrom?: string,
): Promise<void> {
  const roleChanged = before.role !== changes.role;
  const nameChanged = before.fullName !== changes.fullName;
  if (!roleChanged && !nameChanged) return;
  await saveLogged(doc(firestore, "admins", before.id), { fullName: changes.fullName, role: changes.role }, {
    action: restoredFrom ? "admin.restore" : roleChanged ? "admin.role_change" : "admin.edit",
    targetType: "admin", targetId: before.id, targetLabel: changes.fullName,
    before: { ...(nameChanged ? { fullName: before.fullName } : {}), ...(roleChanged ? { role: before.role } : {}) },
    after: { ...(nameChanged ? { fullName: changes.fullName } : {}), ...(roleChanged ? { role: changes.role } : {}), ...(restoredFrom ? { _restoredFrom: restoredFrom } : {}) },
  });
}

/** Switches an account off (with why, e.g. "Left the blood bank") or back on. */
export async function setAdminActive(
  admin: Pick<AdminRecord, "id" | "fullName">, active: boolean, who: { adminId: string; reason: string },
): Promise<void> {
  const reason = who.reason.trim();
  if (!active && !reason) throw new Error("Say why the account is being switched off.");
  await saveLogged(doc(firestore, "admins", admin.id), {
    active,
    deactivatedAt: active ? null : serverTimestamp(),
    deactivatedBy: active ? null : who.adminId,
    deactivationReason: active ? null : reason,
  }, {
    action: active ? "admin.reactivate" : "admin.deactivate", targetType: "admin", targetId: admin.id, targetLabel: admin.fullName,
    before: { active: !active }, after: { active }, reason: reason || null,
  });
}

export async function sendAdminPasswordReset(admin: Pick<AdminRecord, "id" | "fullName" | "email">): Promise<void> {
  await sendPasswordResetEmail(firebaseAuth, admin.email);
  await recordActivity({ action: "admin.password_reset_sent", targetType: "admin", targetId: admin.id, targetLabel: admin.fullName, after: { to: admin.email } });
}

/** The domain admin emails must use, or "" when any email is accepted. */
export async function setAdminEmailDomain(domain: string, adminId: string, previous = "", restoredFrom?: string): Promise<void> {
  const clean = domain.trim().toLowerCase().replace(/^@/, "");
  if (clean && !/^[a-z0-9-]+(\.[a-z0-9-]+)+$/.test(clean)) throw new Error("Enter a domain such as pdn.gov.my.");
  await saveLogged(doc(firestore, "settings", "console"), { adminEmailDomain: clean, updatedBy: adminId, updatedAt: serverTimestamp() }, {
    action: restoredFrom ? "settings.restore" : "settings.email_domain", targetType: "settings", targetId: "console", targetLabel: "Admin email domain",
    before: { adminEmailDomain: previous }, after: { adminEmailDomain: clean, ...(restoredFrom ? { _restoredFrom: restoredFrom } : {}) },
  }, "set");
}

/** Why an email cannot be used for a new admin under the domain setting, or null. */
export function domainProblem(email: string, domain: string): string | null {
  if (!domain) return null;
  return email.trim().toLowerCase().endsWith(`@${domain}`) ? null : `Only @${domain} emails can be admins (set below the table).`;
}
