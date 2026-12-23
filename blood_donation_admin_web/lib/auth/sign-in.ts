import { FirebaseError } from "firebase/app";
import { sendPasswordResetEmail, signInWithEmailAndPassword, signOut } from "firebase/auth";
import { doc, getDoc, serverTimestamp, updateDoc } from "firebase/firestore";
import { firebaseAuth, firestore } from "@/lib/firebase/client";
import { AdminSchema, canUseConsole, type Admin } from "@/lib/models/admin";

export class NotAnAdminError extends Error {
  constructor() { super("not_an_admin"); this.name = "NotAnAdminError"; }
}
export class AccountDeactivatedError extends Error {
  constructor() { super("account_deactivated"); this.name = "AccountDeactivatedError"; }
}
export class StaffUseAppError extends Error {
  constructor() { super("staff_use_app"); this.name = "StaffUseAppError"; }
}

export async function signInAsAdmin(email: string, password: string): Promise<Admin> {
  const cred = await signInWithEmailAndPassword(firebaseAuth, email, password);
  const uid = cred.user.uid;

  const snap = await getDoc(doc(firestore, "admins", uid));
  if (!snap.exists()) {
    await signOut(firebaseAuth);
    throw new NotAnAdminError();
  }

  const raw = snap.data() as Record<string, unknown>;
  const admin = AdminSchema.parse({
    id: snap.id,
    fullName: raw.fullName,
    email: raw.email,
    role: raw.role,
    createdBy: raw.createdBy,
    active: raw.active ?? true,
    createdAt: (raw.createdAt as { toDate(): Date } | undefined)?.toDate() ?? new Date(),
  });

  if (!admin.active) {
    await signOut(firebaseAuth);
    throw new AccountDeactivatedError();
  }
  if (!canUseConsole(admin.role)) {
    await signOut(firebaseAuth);
    throw new StaffUseAppError();
  }

  await noteSignIn(uid, raw.lastLoginAt);
  return admin;
}

/** Where the previous sign-in is kept for the "you last signed in…" notice after signing in. */
export const PREVIOUS_SIGN_IN_KEY = "previous-sign-in";

/**
 * Records this sign-in (Admin Management shows each admin's last one) and
 * keeps the one before it for the notice shown after signing in, so someone
 * whose account was used by another person can see it at once.
 */
async function noteSignIn(uid: string, previous: unknown): Promise<void> {
  const before = (previous as { toDate?: () => Date } | undefined)?.toDate?.();
  try {
    if (before) window.sessionStorage.setItem(PREVIOUS_SIGN_IN_KEY, before.toISOString());
    else window.sessionStorage.removeItem(PREVIOUS_SIGN_IN_KEY);
  } catch { /* no storage: no notice */ }
  try {
    await updateDoc(doc(firestore, "admins", uid), { lastLoginAt: serverTimestamp() });
  } catch { /* signing in still works if this is refused */ }
}

/**
 * Asks Firebase to email a password reset link. Any admin, super admins
 * included, can ask for their own; the link only goes to the account's own
 * inbox. An unknown email is answered the same as a known one, so the page
 * never tells anyone which emails have accounts.
 */
export async function requestPasswordReset(email: string): Promise<void> {
  try {
    await sendPasswordResetEmail(firebaseAuth, email.trim());
  } catch (e) {
    if (e instanceof FirebaseError && e.code === "auth/user-not-found") return;
    throw e;
  }
}
