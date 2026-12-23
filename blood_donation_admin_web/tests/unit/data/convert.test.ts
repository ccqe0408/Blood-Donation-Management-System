import { describe, it, expect } from "vitest";
import { toIso } from "@/lib/data/convert";

describe("toIso", () => {
  it("turns a Firestore timestamp into an ISO string", () => {
    const ts = { toDate: () => new Date("2026-10-26T09:00:00.000Z") };
    expect(toIso(ts)).toBe("2026-10-26T09:00:00.000Z");
  });

  it("accepts a plain Date", () => {
    expect(toIso(new Date("2026-01-01T00:00:00.000Z"))).toBe("2026-01-01T00:00:00.000Z");
  });

  it("gives null for a missing value", () => {
    expect(toIso(null)).toBeNull();
    expect(toIso(undefined)).toBeNull();
    expect(toIso("2026-01-01")).toBeNull();
  });
});
