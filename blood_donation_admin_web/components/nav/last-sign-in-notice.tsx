"use client";
import { useSyncExternalStore } from "react";
import { X } from "lucide-react";
import { PREVIOUS_SIGN_IN_KEY } from "@/lib/auth/sign-in";
import { formatDateTime } from "@/lib/utils/format";

const listeners = new Set<() => void>();
const subscribe = (fn: () => void) => { listeners.add(fn); return () => listeners.delete(fn); };
const read = () => { try { return window.sessionStorage.getItem(PREVIOUS_SIGN_IN_KEY); } catch { return null; } };

/**
 * Shown once after signing in: when this account last signed in before now,
 * so someone whose account was used by another person notices straight away.
 */
export function LastSignInNotice() {
  const previous = useSyncExternalStore(subscribe, read, () => null);
  if (!previous) return null;
  const dismiss = () => {
    try { window.sessionStorage.removeItem(PREVIOUS_SIGN_IN_KEY); } catch { /* nothing to clear */ }
    listeners.forEach((fn) => fn());
  };
  return (
    <div role="status" className="flex items-start gap-3 border-b bg-secondary/60 px-4 py-2.5 text-sm sm:px-6 lg:px-8 print:hidden">
      <p className="flex-1">
        You last signed in on <span className="font-medium">{formatDateTime(previous)}</span>.{" "}
        <span className="text-muted-foreground">Not you? Change your password in My Profile and tell a super admin straight away.</span>
      </p>
      <button type="button" onClick={dismiss} aria-label="Dismiss" className="grid h-6 w-6 shrink-0 place-items-center rounded hover:bg-secondary">
        <X className="h-4 w-4" aria-hidden />
      </button>
    </div>
  );
}
