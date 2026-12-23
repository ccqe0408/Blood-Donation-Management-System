"use client";
import { useState } from "react";

export type SortDir = "asc" | "desc";
export type SortState<K extends string> = { key: K; dir: SortDir } | null;
export type SortValue = string | number | null | undefined;

/**
 * Click-to-sort for a table's column headers. The first click on a column
 * sorts it ascending (oldest first, A to Z, low to high), the next click
 * reverses it. With no column chosen the page keeps its own default order.
 */
export function useSort<K extends string>() {
  const [sort, setSort] = useState<SortState<K>>(null);
  const toggle = (key: K) =>
    setSort((s) => (s && s.key === key ? { key, dir: s.dir === "asc" ? "desc" : "asc" } : { key, dir: "asc" }));
  return { sort, toggle };
}

function isBlank(v: SortValue): boolean {
  return v === null || v === undefined || v === "" || (typeof v === "number" && Number.isNaN(v));
}

/** Compares two cell values: numbers by size, text without regard to case. */
export function compareValues(a: SortValue, b: SortValue): number {
  if (typeof a === "number" && typeof b === "number") return a - b;
  return String(a).localeCompare(String(b), undefined, { sensitivity: "base", numeric: true });
}

/**
 * Rows in the chosen order. Empty cells always go last, whichever way the
 * column is sorted, and rows that tie keep the order they came in.
 */
export function sortRows<T, K extends string>(rows: T[], sort: SortState<K>, value: Record<K, (row: T) => SortValue>): T[] {
  if (!sort) return rows;
  const get = value[sort.key];
  const sign = sort.dir === "asc" ? 1 : -1;
  return rows
    .map((row, i) => ({ row, i, v: get(row) }))
    .sort((x, y) => {
      const xb = isBlank(x.v);
      const yb = isBlank(y.v);
      if (xb || yb) return xb === yb ? x.i - y.i : xb ? 1 : -1;
      return sign * compareValues(x.v, y.v) || x.i - y.i;
    })
    .map((x) => x.row);
}
