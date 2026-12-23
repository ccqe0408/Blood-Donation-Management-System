import { describe, it, expect, vi, beforeEach } from "vitest";
import {
  signInAsAdmin,
  requestPasswordReset,
  NotAnAdminError,
  AccountDeactivatedError,
  StaffUseAppError, PREVIOUS_SIGN_IN_KEY } from "@/lib/auth/sign-in";
import { sendPasswordResetEmail, signInWithEmailAndPassword, signOut } from "firebase/auth";
import { FirebaseError } from "firebase/app";
import { doc, getDoc, updateDoc } from "firebase/firestore";

vi.mock("firebase/auth");
vi.mock("firebase/firestore");
vi.mock("@/lib/firebase/client", () => ({
  firebaseAuth: {},
  firestore: {},
}));

const mockSignIn = signInWithEmailAndPassword as unknown as ReturnType<typeof vi.fn>;
const mockSignOut = signOut as unknown as ReturnType<typeof vi.fn>;
const mockDoc = doc as unknown as ReturnType<typeof vi.fn>;
const mockGetDoc = getDoc as unknown as ReturnType<typeof vi.fn>;

beforeEach(() => {
  vi.resetAllMocks();
  mockDoc.mockReturnValue({} as never);
  mockSignOut.mockResolvedValue(undefined);
});

describe("signInAsAdmin", () => {
  it("records the sign-in and keeps the one before it for the notice", async () => {
    window.sessionStorage.clear();
    mockSignIn.mockResolvedValue({ user: { uid: "uid-1" } });
    mockGetDoc.mockResolvedValue({
      exists: () => true,
      id: "uid-1",
      data: () => ({
        fullName: "Test", email: "a@x.com", role: "admin", active: true,
        createdAt: { toDate: () => new Date("2025-01-01") },
        lastLoginAt: { toDate: () => new Date("2026-12-15T06:02:00Z") },
      }),
    });
    await signInAsAdmin("a@x.com", "pw");
    expect(updateDoc).toHaveBeenCalledWith(expect.anything(), { lastLoginAt: undefined });
    expect(window.sessionStorage.getItem(PREVIOUS_SIGN_IN_KEY)).toBe("2026-12-15T06:02:00.000Z");
  });

  it("returns the admin when doc exists and active", async () => {
    mockSignIn.mockResolvedValue({ user: { uid: "uid-1" } });
    mockGetDoc.mockResolvedValue({
      exists: () => true,
      id: "uid-1",
      data: () => ({
        fullName: "Test",
        email: "a@x.com",
        role: "admin",
        active: true,
        createdAt: { toDate: () => new Date("2025-01-01") },
      }),
    });

    const admin = await signInAsAdmin("a@x.com", "pw");
    expect(admin.id).toBe("uid-1");
    expect(admin.role).toBe("admin");
    expect(admin.active).toBe(true);
    expect(admin.fullName).toBe("Test");
    expect(admin.createdBy).toBeUndefined();
  });

  it("throws NotAnAdminError + signs out when admins/{uid} missing", async () => {
    mockSignIn.mockResolvedValue({ user: { uid: "uid-2" } });
    mockGetDoc.mockResolvedValue({ exists: () => false });

    await expect(signInAsAdmin("a@x.com", "pw")).rejects.toBeInstanceOf(NotAnAdminError);
    expect(mockSignOut).toHaveBeenCalledOnce();
  });

  it("throws AccountDeactivatedError + signs out when active=false", async () => {
    mockSignIn.mockResolvedValue({ user: { uid: "uid-3" } });
    mockGetDoc.mockResolvedValue({
      exists: () => true,
      id: "uid-3",
      data: () => ({
        fullName: "Test",
        email: "a@x.com",
        role: "admin",
        active: false,
        createdAt: { toDate: () => new Date() },
      }),
    });

    await expect(signInAsAdmin("a@x.com", "pw")).rejects.toBeInstanceOf(AccountDeactivatedError);
    expect(mockSignOut).toHaveBeenCalledOnce();
  });
});

describe("signInAsAdmin for on-site staff", () => {
  it("turns staff away from the console and signs them out", async () => {
    mockSignIn.mockResolvedValue({ user: { uid: "uid-4" } });
    mockGetDoc.mockResolvedValue({
      exists: () => true,
      id: "uid-4",
      data: () => ({ fullName: "Staff", email: "s@x.com", role: "staff", active: true, createdAt: { toDate: () => new Date() } }),
    });

    await expect(signInAsAdmin("s@x.com", "pw")).rejects.toBeInstanceOf(StaffUseAppError);
    expect(mockSignOut).toHaveBeenCalledOnce();
  });
});

describe("requestPasswordReset", () => {
  it("asks Firebase to email a reset link to the trimmed address", async () => {
    vi.mocked(sendPasswordResetEmail).mockResolvedValue(undefined);
    await requestPasswordReset("  siti@example.com ");
    expect(sendPasswordResetEmail).toHaveBeenCalledWith({}, "siti@example.com");
  });

  it("answers an unknown email the same as a known one", async () => {
    vi.mocked(sendPasswordResetEmail).mockRejectedValue(new FirebaseError("auth/user-not-found", "no user"));
    await expect(requestPasswordReset("nobody@example.com")).resolves.toBeUndefined();
  });

  it("passes on other failures so the page can explain them", async () => {
    vi.mocked(sendPasswordResetEmail).mockRejectedValue(new FirebaseError("auth/too-many-requests", "slow down"));
    await expect(requestPasswordReset("siti@example.com")).rejects.toThrow("slow down");
  });
});
