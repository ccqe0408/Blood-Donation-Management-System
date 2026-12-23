"use client";
import { cn } from "@/lib/utils/cn";

/** What is wrong with each field, by field name. */
export type FieldErrors<K extends string = string> = Partial<Record<K, string>>;

/** The reason under a field that needs changing. */
export function FieldError({ message, id }: { message?: string; id?: string }) {
  return message ? <p id={id} className="text-xs text-destructive">{message}</p> : null;
}

/** At the top of a form after a failed submit: how many fields need changing. */
export function ErrorSummary({ errors, className }: { errors: FieldErrors; className?: string }) {
  const count = Object.values(errors).filter(Boolean).length;
  if (count === 0) return null;
  return (
    <p role="alert" className={cn("rounded-lg border border-destructive/30 bg-destructive/5 px-3 py-2 text-sm text-destructive", className)}>
      {count === 1 ? "1 field needs changing." : `${count} fields need changing.`} Each one is marked below.
    </p>
  );
}

/** Red border for a field with an error. */
export const invalidClass = (message?: string) => (message ? "border-destructive focus-visible:border-destructive" : undefined);

/**
 * Moves to the first field with an error, in form order, scrolling it into
 * view. `ids` maps each field name to the id of the control to focus.
 */
export function focusFirstError<K extends string>(errors: FieldErrors<K>, order: K[], ids: Partial<Record<K, string>> = {}) {
  const first = order.find((k) => errors[k]);
  if (!first) return;
  const el = document.getElementById(ids[first] ?? first);
  el?.scrollIntoView?.({ block: "center", behavior: "smooth" });
  el?.focus({ preventScroll: true });
}
