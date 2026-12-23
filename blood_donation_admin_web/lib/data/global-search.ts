import { compact } from "@/lib/utils/donor-identity";

/** Something the search box can open. */
export interface SearchItem {
  kind: "donor" | "donation" | "appeal" | "event";
  id: string;
  /** What the row says first: a name, or a number such as APL-2026-0012. */
  title: string;
  /** What else helps tell it apart. */
  detail: string;
  href: string;
  /** Text the query is matched against, beyond the title. */
  numbers: string[];
  /** For donors: the IC or passport, matched on its last 4 characters. */
  icPassport?: string;
}

export const SEARCH_GROUPS: { kind: SearchItem["kind"]; label: string }[] = [
  { kind: "donor", label: "Donors" },
  { kind: "donation", label: "Donation Records" },
  { kind: "appeal", label: "Appeals" },
  { kind: "event", label: "Events" },
];

/**
 * Finds what was typed: a donor by name, the last 4 of their IC, or blood
 * number (BD-…); a donation (DON-…), appeal (APL-…) or event (EVT-…) by
 * number, and events and appeals by name or hospital. Numbers are compared
 * without dashes, spaces or case. At most [perGroup] in each group.
 */
export function searchAll(items: SearchItem[], query: string, perGroup = 5): { kind: SearchItem["kind"]; label: string; items: SearchItem[] }[] {
  const q = query.trim().toLowerCase();
  if (q.length < 2) return [];
  const qNumber = compact(q);
  const lastFour = /^[0-9a-z]{4}$/i.test(q) ? q : null;
  const matches = (item: SearchItem) =>
    item.title.toLowerCase().includes(q) ||
    (qNumber.length >= 2 && item.numbers.some((n) => compact(n).includes(qNumber))) ||
    (lastFour !== null && !!item.icPassport && compact(item.icPassport).endsWith(lastFour));
  return SEARCH_GROUPS
    .map((g) => ({ ...g, items: items.filter((i) => i.kind === g.kind && matches(i)).slice(0, perGroup) }))
    .filter((g) => g.items.length > 0);
}
