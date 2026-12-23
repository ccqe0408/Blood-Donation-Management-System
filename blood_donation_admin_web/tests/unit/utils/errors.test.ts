import { describe, it, expect } from "vitest";
import { FirebaseError } from "firebase/app";
import { friendlyError } from "@/lib/utils/errors";

describe("friendlyError", () => {
  it("rewords Firebase errors for staff", () => {
    expect(friendlyError(new FirebaseError("permission-denied", "Missing or insufficient permissions.")))
      .toMatch(/^You are not allowed to do this\./);
    expect(friendlyError(new FirebaseError("unavailable", "offline"))).toMatch(/^No connection to the server/);
    expect(friendlyError(new FirebaseError("auth/too-many-requests", "x"))).toBe("Too many tries. Wait a few minutes and try again.");
    expect(friendlyError(new FirebaseError("resource-exhausted", "x"))).toBe("Something went wrong (resource-exhausted). Try again.");
  });

  it("passes the console's own messages through and falls back for anything else", () => {
    expect(friendlyError(new Error("Nothing was changed."))).toBe("Nothing was changed.");
    expect(friendlyError("boom", "Could not save.")).toBe("Could not save.");
  });
});
