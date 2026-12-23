import { describe, it, expect } from "vitest";
import { sortRows } from "@/lib/hooks/use-sort";

type Row = { name: string; n: number | null };
const rows: Row[] = [
  { name: "beta", n: 2 },
  { name: "Alpha", n: null },
  { name: "gamma", n: 10 },
  { name: "alpha", n: 1 },
];
const value = { name: (r: Row) => r.name, n: (r: Row) => r.n };

describe("sortRows", () => {
  it("keeps the given order when no column is chosen", () => {
    expect(sortRows(rows, null, value)).toBe(rows);
  });

  it("sorts text without regard to case, ties keep their order", () => {
    expect(sortRows(rows, { key: "name", dir: "asc" }, value).map((r) => r.name)).toEqual(["Alpha", "alpha", "beta", "gamma"]);
    expect(sortRows(rows, { key: "name", dir: "desc" }, value).map((r) => r.name)).toEqual(["gamma", "beta", "Alpha", "alpha"]);
  });

  it("sorts numbers by size and puts empty cells last both ways", () => {
    expect(sortRows(rows, { key: "n", dir: "asc" }, value).map((r) => r.n)).toEqual([1, 2, 10, null]);
    expect(sortRows(rows, { key: "n", dir: "desc" }, value).map((r) => r.n)).toEqual([10, 2, 1, null]);
  });
});
