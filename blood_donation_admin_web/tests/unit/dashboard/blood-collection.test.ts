import { describe, it, expect } from "vitest";
import {
  COLLECTION_TARGET_ML,
  collectionWindowStart,
  collectionLevel,
  collectionLevelColor,
} from "@/lib/dashboard/blood-collection";

describe("blood-collection", () => {
  it("counts today and the 34 days before it, across a month end", () => {
    expect(collectionWindowStart(new Date(2026, 10, 2, 15))).toEqual(new Date(2026, 8, 29));
  });

  it("measures each type against its own target, so a rare type is not always low", () => {
    expect(COLLECTION_TARGET_ML["O+"]).toBeGreaterThan(COLLECTION_TARGET_ML["AB-"]);
    expect(collectionLevel("AB-", 450)).toBe("Sufficient");
    expect(collectionLevel("O+", 450)).toBe("Low");
  });

  it("counts nothing collected as Low", () => {
    expect(collectionLevel("O+", 0)).toBe("Low");
  });

  it("uses the same thresholds as the admin app: up to 40% Low, up to 70% Medium", () => {
    expect(collectionLevel("O+", 3600)).toBe("Low");
    expect(collectionLevel("O+", 3601)).toBe("Medium");
    expect(collectionLevel("O+", 6300)).toBe("Medium");
    expect(collectionLevel("O+", 6301)).toBe("Sufficient");
  });

  it("colours each level", () => {
    expect(collectionLevelColor("Low")).toBe("#C8173A");
    expect(collectionLevelColor("Medium")).toBe("#A35A00");
    expect(collectionLevelColor("Sufficient")).toBe("#16794A");
  });
});
