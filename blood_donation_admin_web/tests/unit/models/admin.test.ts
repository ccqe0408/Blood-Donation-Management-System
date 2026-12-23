import { describe, it, expect } from "vitest";
import { AdminSchema } from "@/lib/models/admin";

describe("AdminSchema", () => {
  it("parses a minimal admin doc with defaults", () => {
    const result = AdminSchema.parse({
      id: "uid-1",
      fullName: "Test Admin",
      email: "a@x.com",
      role: "admin",
      createdAt: new Date(),
    });
    expect(result.active).toBe(true);
    expect(result.role).toBe("admin");
  });

  it("rejects unknown role", () => {
    expect(() =>
      AdminSchema.parse({
        id: "uid-1",
        fullName: "Test Admin",
        email: "a@x.com",
        role: "wizard",
        createdAt: new Date(),
      }),
    ).toThrow();
  });

  it("treats active=false as inactive", () => {
    const result = AdminSchema.parse({
      id: "uid-1",
      fullName: "Test Admin",
      email: "a@x.com",
      role: "super_admin",
      active: false,
      createdAt: new Date(),
    });
    expect(result.active).toBe(false);
  });
});
