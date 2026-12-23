import { describe, it, expect } from "vitest";
import { filtersToQuery, readFilters } from "@/lib/hooks/use-url-filters";

const DEFAULTS = { tab: "active", q: "", blood: [] as string[] };

describe("URL filters", () => {
  it("reads values from the query string, lists split on commas, missing keys keep their default", () => {
    expect(readFilters(DEFAULTS, new URLSearchParams("tab=all&blood=O-,A-"))).toEqual({ tab: "all", q: "", blood: ["O-", "A-"] });
    expect(readFilters(DEFAULTS, new URLSearchParams(""))).toEqual(DEFAULTS);
  });

  it("writes only values that differ from the default, keeping other parameters", () => {
    expect(filtersToQuery({ tab: "active", q: "kl", blood: ["O-", "A-"] }, DEFAULTS, "id=x&q=old")).toBe("id=x&q=kl&blood=O-%2CA-");
    expect(filtersToQuery(DEFAULTS, DEFAULTS, "tab=all&blood=O-")).toBe("");
  });
});
