import type { AuditEntry } from "./audit-log";
import { ROLE_LABELS, type AdminRole } from "@/lib/models/admin";
import { dateKey } from "@/lib/dashboard/date-ranges";

/** Where an entry's target opens, or null for something without a page (an export). */
export function targetHref(e: Pick<AuditEntry, "targetType" | "targetId">): string | null {
  switch (e.targetType) {
    case "donor": return `/donors/view?id=${e.targetId}`;
    case "appeal": return `/emergency/view?id=${e.targetId}`;
    case "event": return `/events/view?id=${e.targetId}`;
    case "donation": return `/donations?record=${e.targetId}`;
    case "admin": return `/admins`;
    default: return null;
  }
}

/** An ISO time with a zone (Z or +hh:mm) is shown in Malaysia time; one without a zone is shown as written. */
function malaysiaTime(v: string): string {
  const t = Date.parse(v);
  if (!/(Z|[+-]\d{2}:?\d{2})$/.test(v) || Number.isNaN(t)) return v.slice(0, 16).replace("T", " ");
  return new Date(t + 8 * 60 * 60 * 1000).toISOString().slice(0, 16).replace("T", " ");
}

const show = (v: unknown, key = ""): string => {
  if (v === null || v === undefined || v === "") return "—";
  if (key === "role" && typeof v === "string" && v in ROLE_LABELS) return ROLE_LABELS[v as AdminRole];
  if (typeof v === "object" && typeof (v as { lat?: unknown }).lat === "number" && typeof (v as { lng?: unknown }).lng === "number") {
    const { lat, lng } = v as { lat: number; lng: number };
    return `map pin ${lat.toFixed(4)}, ${lng.toFixed(4)}`;
  }
  if (typeof v === "boolean") return v ? "yes" : "no";
  if (typeof v === "string" && /^\d{4}-\d{2}-\d{2}T/.test(v)) return malaysiaTime(v);
  if (typeof v === "object") return JSON.stringify(v);
  return String(v);
};

/**
 * What changed, as "field: before → after" for each field that differs, then
 * anything only in `after` (what was created or sent). Long lists are cut.
 */
export function changeLines(e: Pick<AuditEntry, "before" | "after">, max = 6): string[] {
  const before = e.before ?? {};
  const after = e.after ?? {};
  const lines: string[] = [];
  // Keys starting with _ are kept for restoring (ids), not for reading.
  const shown = (key: string) => key !== "changes" && !key.startsWith("_");
  for (const key of Object.keys(after).filter(shown)) {
    const a = after[key];
    if (key in before) {
      if (show(before[key], key) !== show(a, key)) lines.push(`${key}: ${show(before[key], key)} → ${show(a, key)}`);
    } else {
      lines.push(`${key}: ${show(a, key)}`);
    }
  }
  for (const key of Object.keys(before).filter(shown)) {
    if (!(key in after)) lines.push(`${key}: ${show(before[key], key)} → —`);
  }
  return lines.length > max ? [...lines.slice(0, max), `and ${lines.length - max} more`] : lines;
}

export interface ActivityFilter {
  actor: string;
  /** An action group's prefix, e.g. "appeal.", or a full action. */
  action: string;
  /** Entries about one thing (a donor, an appeal…). */
  target: string;
  bounds: { from: string; to: string } | null;
}

/** Entries that match, newest first. */
export function filterActivity(entries: AuditEntry[], f: ActivityFilter): AuditEntry[] {
  return entries
    .filter((e) =>
      (!f.actor || e.actorId === f.actor) &&
      (!f.action || e.action === f.action || (f.action.endsWith(".") && e.action.startsWith(f.action))) &&
      (!f.target || e.targetId === f.target) &&
      (!f.bounds || (e.at !== null && dateKey(e.at) >= f.bounds.from && dateKey(e.at) <= f.bounds.to)))
    .sort((a, b) => (b.at ?? "9").localeCompare(a.at ?? "9"));
}
