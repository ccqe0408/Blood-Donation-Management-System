import { describe, it, expect } from "vitest";
import { BLOOD_TYPES, bloodTypeColor } from "@/lib/utils/blood-type-colors";

describe("blood-type-colors", () => {
  it("lists all 8 blood types in the mobile app's order", () => {
    expect(BLOOD_TYPES).toEqual(["O+", "O-", "A+", "A-", "B+", "B-", "AB+", "AB-"]);
  });

  it("maps each known type to its mobile-app hex color", () => {
    expect(bloodTypeColor("O+")).toBe("#2E7D32");
    expect(bloodTypeColor("O-")).toBe("#1B5E20");
    expect(bloodTypeColor("A+")).toBe("#C62828");
    expect(bloodTypeColor("A-")).toBe("#8E0000");
    expect(bloodTypeColor("B+")).toBe("#1565C0");
    expect(bloodTypeColor("B-")).toBe("#0D47A1");
    expect(bloodTypeColor("AB+")).toBe("#6A1B9A");
    expect(bloodTypeColor("AB-")).toBe("#4A148C");
  });

  it("falls back to grey for an unknown type", () => {
    expect(bloodTypeColor("XYZ")).toBe("#9E9E9E");
  });
});
