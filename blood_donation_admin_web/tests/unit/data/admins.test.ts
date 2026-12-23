import { describe, it, expect, vi, beforeEach } from "vitest";
import { deleteApp, initializeApp } from "firebase/app";
import { createUserWithEmailAndPassword, getAuth, sendPasswordResetEmail, signOut } from "firebase/auth";
import { setDoc, updateDoc } from "firebase/firestore";
import {
  adminFromDoc, createAdminAccount, invitePending, longUnused, randomPassword, roleChangeEffect, setAdminActive, sortedAdmins, updateAdmin, type AdminRecord,
} from "@/lib/data/admins";

vi.mock("@/lib/firebase/client", () => ({
  firestore: { name: "db" }, firebaseAuth: { name: "current-session" }, firebaseApp: { options: { apiKey: "k" } },
}));
vi.mock("firebase/app", () => ({
  initializeApp: vi.fn((_options: unknown, name: string) => ({ name })),
  deleteApp: vi.fn(async () => {}),
}));
vi.mock("firebase/auth", () => ({
  getAuth: vi.fn((app: { name: string }) => ({ name: `auth-of-${app.name}` })),
  createUserWithEmailAndPassword: vi.fn(),
  signOut: vi.fn(async () => {}),
  sendPasswordResetEmail: vi.fn(async () => {}),
}));
// Changes are saved with their log entry; here they show as the plain write.
vi.mock("@/lib/data/audit-log", async (orig) => (await import("../helpers/plain-logged-writes")).withPlainLoggedWrites(await orig<object>()));
vi.mock("firebase/firestore", () => ({
  doc: vi.fn((_db: unknown, ...path: string[]) => ({ path: path.join("/") })),
  setDoc: vi.fn(async () => {}),
  updateDoc: vi.fn(async () => {}),
  serverTimestamp: vi.fn(() => "SERVER_TIME"),
}));

beforeEach(() => vi.clearAllMocks());

const input = { fullName: "Siti", email: "Siti@Example.com", role: "admin" as const };

describe("createAdminAccount", () => {
  it("creates the login on a separate app with a password no one sees, saves the admin, and emails an invitation", async () => {
    vi.mocked(createUserWithEmailAndPassword).mockResolvedValueOnce({ user: { uid: "new-uid", delete: vi.fn() } } as never);

    await createAdminAccount(input, "super1");

    const secondaryAuth = vi.mocked(getAuth).mock.results[0].value;
    expect(secondaryAuth.name).not.toBe("current-session");
    expect(createUserWithEmailAndPassword).toHaveBeenCalledWith(secondaryAuth, "siti@example.com", expect.stringMatching(/^.{27}$/));
    expect(setDoc).toHaveBeenCalledWith({ path: "admins/new-uid" }, {
      fullName: "Siti", email: "siti@example.com", role: "admin", createdBy: "super1", createdAt: "SERVER_TIME", invitedAt: "SERVER_TIME", active: true,
    });
    expect(signOut).toHaveBeenCalledWith(secondaryAuth);
    expect(sendPasswordResetEmail).toHaveBeenCalledWith({ name: "current-session" }, "siti@example.com", expect.anything());
    expect(deleteApp).toHaveBeenCalledWith(vi.mocked(initializeApp).mock.results[0].value);
  });

  it("removes the new login again when saving the admin fails, so the email can be tried again", async () => {
    const remove = vi.fn(async () => {});
    vi.mocked(createUserWithEmailAndPassword).mockResolvedValueOnce({ user: { uid: "new-uid", delete: remove } } as never);
    vi.mocked(setDoc).mockRejectedValueOnce(new Error("offline"));

    await expect(createAdminAccount(input, "super1")).rejects.toThrow("offline");
    expect(remove).toHaveBeenCalled();
    expect(sendPasswordResetEmail).not.toHaveBeenCalled();
    expect(deleteApp).toHaveBeenCalled();
  });

  it("keeps the current session when creation fails", async () => {
    vi.mocked(createUserWithEmailAndPassword).mockRejectedValueOnce(new Error("auth/email-already-in-use"));

    await expect(createAdminAccount(input, "super1")).rejects.toThrow("auth/email-already-in-use");
    expect(setDoc).not.toHaveBeenCalled();
    expect(deleteApp).toHaveBeenCalled();
    expect(signOut).not.toHaveBeenCalledWith({ name: "current-session" });
  });
});

describe("updateAdmin", () => {
  it("changes only the name and role", async () => {
    await updateAdmin({ id: "a2", fullName: "Siti", role: "admin" }, { fullName: "Siti Aminah", role: "super_admin" });
    expect(updateDoc).toHaveBeenCalledWith({ path: "admins/a2" }, { fullName: "Siti Aminah", role: "super_admin" });
  });
});

describe("adminFromDoc / sortedAdmins", () => {
  it("treats an admin saved before 'active' existed as active", () => {
    expect(adminFromDoc("a1", { fullName: "A", email: "a@x.com", role: "admin" }).active).toBe(true);
  });

  it("keeps the staff role", () => {
    expect(adminFromDoc("s1", { fullName: "S", email: "s@x.com", role: "staff" }).role).toBe("staff");
    expect(adminFromDoc("x1", { fullName: "X", email: "x@x.com", role: "unknown" }).role).toBe("admin");
  });

  it("lists staff after admins", () => {
    const admins: AdminRecord[] = [
      { id: "1", fullName: "Alan", email: "a@x.com", role: "staff", active: true },
      { id: "2", fullName: "Zed", email: "z@x.com", role: "admin", active: true },
    ];
    expect(sortedAdmins(admins).map((a) => a.fullName)).toEqual(["Zed", "Alan"]);
  });

  it("lists super admins first, then by name", () => {
    const admins: AdminRecord[] = [
      { id: "1", fullName: "Zara", email: "z@x.com", role: "admin", active: true },
      { id: "2", fullName: "Ben", email: "b@x.com", role: "super_admin", active: true },
      { id: "3", fullName: "Amy", email: "a@x.com", role: "admin", active: true },
    ];
    expect(sortedAdmins(admins).map((a) => a.fullName)).toEqual(["Ben", "Amy", "Zara"]);
  });
});

describe("account state", () => {
  const now = new Date("2026-12-18T00:00:00Z");
  it("shows an invitation as pending until the first sign-in", () => {
    expect(invitePending({ invitedAt: "2026-12-01T00:00:00Z", lastLoginAt: null })).toBe(true);
    expect(invitePending({ invitedAt: "2026-12-01T00:00:00Z", lastLoginAt: "2026-12-02T00:00:00Z" })).toBe(false);
    expect(invitePending({ invitedAt: null, lastLoginAt: null })).toBe(false);
  });

  it("flags an active account not used for 90 days", () => {
    expect(longUnused({ active: true, lastLoginAt: "2026-08-01T00:00:00Z", createdAt: null, invitedAt: null }, now)).toBe(true);
    expect(longUnused({ active: true, lastLoginAt: "2026-12-01T00:00:00Z", createdAt: null, invitedAt: null }, now)).toBe(false);
    expect(longUnused({ active: false, lastLoginAt: "2026-01-01T00:00:00Z", createdAt: null, invitedAt: null }, now)).toBe(false);
    // An old account with no sign-in on record counts from the day recording began.
    expect(longUnused({ active: true, lastLoginAt: null, createdAt: "2026-04-15T00:00:00Z", invitedAt: null }, now)).toBe(false);
    expect(longUnused({ active: true, lastLoginAt: null, createdAt: "2026-04-15T00:00:00Z", invitedAt: null }, new Date("2027-04-01T00:00:00Z"))).toBe(true);
  });

  it("makes passwords with a letter and a number, different each time", () => {
    const a = randomPassword();
    expect(a).toMatch(/[A-Za-z]/);
    expect(a).toMatch(/[0-9]/);
    expect(randomPassword()).not.toBe(a);
  });

  it("says what a role change means", () => {
    expect(roleChangeEffect("Ali", "super_admin", "admin")).toMatch("no longer be able to manage admin accounts");
    expect(roleChangeEffect("Ali", "admin", "staff")).toMatch("no longer be able to sign in to the web console");
  });

  it("needs a reason to switch an account off", async () => {
    await expect(setAdminActive({ id: "a2", fullName: "Siti" }, false, { adminId: "s1", reason: " " })).rejects.toThrow("Say why");
    await setAdminActive({ id: "a2", fullName: "Siti" }, false, { adminId: "s1", reason: "Left" });
    expect(updateDoc).toHaveBeenCalledWith({ path: "admins/a2" }, { active: false, deactivatedAt: "SERVER_TIME", deactivatedBy: "s1", deactivationReason: "Left" });
  });
});
