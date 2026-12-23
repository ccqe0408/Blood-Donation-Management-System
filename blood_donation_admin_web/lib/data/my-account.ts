import {
  EmailAuthProvider, reauthenticateWithCredential, updatePassword, verifyBeforeUpdateEmail, type User,
} from "firebase/auth";
import { doc, serverTimestamp, setDoc, writeBatch } from "firebase/firestore";
import { firebaseAuth, firestore } from "@/lib/firebase/client";
import { logInBatch, auditWrite } from "./audit-log";

/**
 * What an admin can change on their own account from My Profile: their name,
 * password and email. Their role stays a super admin's to change, so no one
 * can promote themselves. Each change goes into the activity log; the log is
 * keyed by account ID, so a new name does not break it.
 */

const LETTER = /[A-Za-z]/;
const DIGIT = /[0-9]/;

/** Why a new password is not accepted, or null: at least 8 characters, with a letter and a number. */
export function passwordProblem(next: string): string | null {
  if (next.length < 8) return "Use at least 8 characters.";
  if (!LETTER.test(next) || !DIGIT.test(next)) return "Use at least one letter and one number.";
  return null;
}

function signedIn(): User {
  const user = firebaseAuth.currentUser;
  if (!user || !user.email) throw new Error("You are signed out. Sign in again.");
  return user;
}

/** Firebase asks for the current password again before a password or email change. */
async function confirmPassword(user: User, current: string): Promise<void> {
  await reauthenticateWithCredential(user, EmailAuthProvider.credential(user.email!, current));
}

export async function renameSelf(admin: { id: string; fullName: string }, fullName: string): Promise<void> {
  const name = fullName.trim().replace(/\s+/g, " ");
  if (!name) throw new Error("Enter your full name.");
  if (name.length > 100) throw new Error("Keep your name under 100 characters.");
  if (name === admin.fullName) throw new Error("That is already your name.");
  const batch = writeBatch(firestore);
  batch.update(doc(firestore, "admins", admin.id), { fullName: name });
  logInBatch(batch, {
    actorId: admin.id, action: "admin.rename", targetType: "admin", targetId: admin.id, targetLabel: name,
    before: { fullName: admin.fullName }, after: { fullName: name },
  });
  await batch.commit();
}

export async function changeOwnPassword(admin: { id: string; fullName: string }, current: string, next: string): Promise<void> {
  const problem = passwordProblem(next);
  if (problem) throw new Error(problem);
  if (next === current) throw new Error("Choose a password different from the current one.");
  const user = signedIn();
  await confirmPassword(user, current);
  await updatePassword(user, next);
  const [ref, data] = auditWrite({ actorId: admin.id, action: "admin.password_change", targetType: "admin", targetId: admin.id, targetLabel: admin.fullName });
  await setDoc(ref, data).catch(() => {});
}

/**
 * Sends a link to the new address; the email changes only once it is opened
 * there. Firebase then emails the old address with a link to undo it, in case
 * someone else made the change. The admin record follows once the change is
 * done (see syncOwnEmail).
 */
export async function requestEmailChange(admin: { id: string; fullName: string; email: string }, current: string, newEmail: string): Promise<void> {
  const email = newEmail.trim().toLowerCase();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) throw new Error("Enter a valid email address.");
  if (email === admin.email.toLowerCase()) throw new Error("That is already your email.");
  const user = signedIn();
  await confirmPassword(user, current);
  await verifyBeforeUpdateEmail(user, email, { url: `${window.location.origin}/login` });
  const [ref, data] = auditWrite({
    actorId: admin.id, action: "admin.email_change_request", targetType: "admin", targetId: admin.id, targetLabel: admin.fullName,
    before: { email: admin.email }, after: { email },
  });
  await setDoc(ref, data).catch(() => {});
}

/**
 * After the new address was confirmed, the sign-in email and the admin record
 * differ; the record is brought in line (the rules allow only the email the
 * admin is signed in with) and the change is logged.
 */
export async function syncOwnEmail(admin: { id: string; fullName: string; email: string }, authEmail: string): Promise<void> {
  const batch = writeBatch(firestore);
  batch.update(doc(firestore, "admins", admin.id), { email: authEmail, emailUpdatedAt: serverTimestamp() });
  logInBatch(batch, {
    actorId: admin.id, action: "admin.email_change", targetType: "admin", targetId: admin.id, targetLabel: admin.fullName,
    before: { email: admin.email }, after: { email: authEmail },
  });
  await batch.commit();
}

/** Firebase's error codes for these steps, in words. */
export function accountError(err: unknown, fallback: string): string {
  const code = (err as { code?: string })?.code ?? "";
  if (code === "auth/wrong-password" || code === "auth/invalid-credential" || code === "auth/invalid-login-credentials") return "Your current password is not right.";
  if (code === "auth/too-many-requests") return "Too many tries. Wait a few minutes and try again.";
  if (code === "auth/email-already-in-use") return "Another account already uses that email.";
  if (code === "auth/requires-recent-login") return "Sign out and in again, then try once more.";
  if (code === "auth/weak-password") return "Choose a stronger password.";
  if (code === "auth/network-request-failed") return "No connection. Check the internet and try again.";
  if (err instanceof Error && !code) return err.message;
  return fallback;
}
