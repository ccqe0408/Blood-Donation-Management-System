import { FirebaseError } from "firebase/app";

/**
 * What went wrong, in words staff can act on, instead of an error such as
 * "FirebaseError: Missing or insufficient permissions." - the same wording as
 * the admin app (lib/config/errors.dart). The console's own errors are already
 * worded for staff and pass through; anything else gets [fallback].
 */
export function friendlyError(error: unknown, fallback = "Something went wrong. Try again."): string {
  if (error instanceof FirebaseError) {
    switch (error.code) {
      case "auth/invalid-credential":
      case "auth/wrong-password":
      case "auth/user-not-found":
      case "auth/invalid-email":
        return "Wrong email or password.";
      case "auth/email-already-in-use":
        return "An account with this email already exists.";
      case "auth/weak-password":
        return "The password is too weak. Use at least 6 characters.";
      case "auth/too-many-requests":
        return "Too many tries. Wait a few minutes and try again.";
      case "auth/network-request-failed":
        return "No internet connection. Check the connection and try again.";
      case "auth/user-disabled":
        return "This account has been switched off. Ask a super admin.";
      case "permission-denied":
        return "You are not allowed to do this. Your admin account may have been switched off, or the security rules need deploying.";
      case "unavailable":
      case "deadline-exceeded":
        return "No connection to the server. Check the internet connection and try again.";
      case "not-found":
        return "This record no longer exists. It may have been removed on another device.";
      case "aborted":
      case "failed-precondition":
        return "Someone else changed this at the same time. Try again.";
      default:
        return `Something went wrong (${error.code}). Try again.`;
    }
  }
  if (error instanceof Error && error.message) return error.message;
  return fallback;
}
