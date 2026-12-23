"use client";
import { useEffect, useState } from "react";
import { useSearchParams } from "next/navigation";

export type FilterValues = Record<string, string | string[]>;

const asText = (v: string | string[]) => (Array.isArray(v) ? v.join(",") : v);

/** Filters as read from a query string; keys not given keep their default. */
export function readFilters<T extends FilterValues>(defaults: T, params: Pick<URLSearchParams, "get">): T {
  const out: FilterValues = { ...defaults };
  for (const key of Object.keys(defaults)) {
    const raw = params.get(key);
    if (raw === null) continue;
    out[key] = Array.isArray(defaults[key]) ? raw.split(",").filter(Boolean) : raw;
  }
  return out as T;
}

/** The query string for these filters, leaving out any still at its default. */
export function filtersToQuery<T extends FilterValues>(filters: T, defaults: T, base = ""): string {
  const params = new URLSearchParams(base);
  for (const key of Object.keys(defaults)) {
    const value = asText(filters[key]!);
    if (value === asText(defaults[key]!)) params.delete(key);
    else params.set(key, value);
  }
  return params.toString();
}

/**
 * A list page's filters, kept in the address bar: they survive opening a row
 * and coming back, and the link can be shared or bookmarked. Lists are stored
 * comma-separated (?blood=O-,A-). The page must sit inside a Suspense boundary.
 */
export function useUrlFilters<T extends FilterValues>(defaults: T) {
  const params = useSearchParams();
  const [filters, setFilters] = useState<T>(() => readFilters(defaults, params));

  useEffect(() => {
    const query = filtersToQuery(filters, defaults, window.location.search);
    const url = `${window.location.pathname}${query ? `?${query}` : ""}`;
    if (url !== `${window.location.pathname}${window.location.search}`) window.history.replaceState(null, "", url);
  }, [filters, defaults]);

  const update = (patch: Partial<T>) => setFilters((f) => ({ ...f, ...patch }));
  return { filters, update, reset: (keep: Partial<T> = {}) => setFilters({ ...defaults, ...keep }) };
}
