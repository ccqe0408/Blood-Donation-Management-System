import { describe, it, expect, vi, beforeEach } from "vitest";
import { fireEvent, render, screen } from "@testing-library/react";
import { FirebaseError } from "firebase/app";
import { applyActionCode, confirmPasswordReset, verifyPasswordResetCode } from "firebase/auth";
import { AuthActionClient, passwordProblem } from "@/components/auth/auth-action-client";

vi.mock("firebase/auth");
vi.mock("@/lib/firebase/client", () => ({ firebaseAuth: {} }));
let query = "";
vi.mock("next/navigation", () => ({ useSearchParams: () => new URLSearchParams(query) }));

beforeEach(() => vi.resetAllMocks());

describe("passwordProblem", () => {
  it("asks for 8 characters with a letter and a number, then a matching confirmation", () => {
    expect(passwordProblem("abc12", "abc12")).toBe("rule");
    expect(passwordProblem("abcdefgh", "abcdefgh")).toBe("rule");
    expect(passwordProblem("12345678", "12345678")).toBe("rule");
    expect(passwordProblem("blood2026", "blood2025")).toBe("mismatch");
    expect(passwordProblem("blood2026", "blood2026")).toBeNull();
  });
});

describe("AuthActionClient", () => {
  it("resets the password only once both fields match", async () => {
    query = "mode=resetPassword&oobCode=abc";
    vi.mocked(verifyPasswordResetCode).mockResolvedValue("siti@example.com");
    vi.mocked(confirmPasswordReset).mockResolvedValue(undefined);
    render(<AuthActionClient />);

    expect(await screen.findByText("For siti@example.com")).toBeInTheDocument();
    fireEvent.change(screen.getByLabelText("New password"), { target: { value: "blood2026" } });
    fireEvent.change(screen.getByLabelText("Confirm new password"), { target: { value: "blood2025" } });
    fireEvent.click(screen.getByRole("button", { name: "Save new password" }));
    expect(screen.getByText("The two passwords do not match.")).toBeInTheDocument();
    expect(confirmPasswordReset).not.toHaveBeenCalled();

    fireEvent.change(screen.getByLabelText("Confirm new password"), { target: { value: "blood2026" } });
    fireEvent.click(screen.getByRole("button", { name: "Save new password" }));
    expect(await screen.findByText("Your password has been changed.")).toBeInTheDocument();
    expect(confirmPasswordReset).toHaveBeenCalledWith({}, "abc", "blood2026");
  });

  it("says so when the link was already used", async () => {
    query = "mode=resetPassword&oobCode=old";
    vi.mocked(verifyPasswordResetCode).mockRejectedValue(new FirebaseError("auth/invalid-action-code", "used"));
    render(<AuthActionClient />);
    expect(await screen.findByRole("alert")).toHaveTextContent("This link is not valid");
  });

  it("verifies a donor's email, in Malay when the email was Malay", async () => {
    query = "mode=verifyEmail&oobCode=v1&lang=ms";
    vi.mocked(applyActionCode).mockResolvedValue(undefined);
    render(<AuthActionClient />);
    expect(await screen.findByText("E-mel anda telah disahkan.")).toBeInTheDocument();
    expect(applyActionCode).toHaveBeenCalledTimes(1);
  });
});
