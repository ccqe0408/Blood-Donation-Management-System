import { describe, it, expect, vi, beforeEach } from "vitest";
import { cleanup, fireEvent, render, screen } from "@testing-library/react";
import { NextIntlClientProvider } from "next-intl";
import { FirebaseError } from "firebase/app";
import messages from "@/messages/en.json";
import { ForgotPasswordForm } from "@/components/auth/forgot-password-form";
import { requestPasswordReset } from "@/lib/auth/sign-in";

vi.mock("@/lib/auth/sign-in", () => ({ requestPasswordReset: vi.fn() }));

function renderForm(initialEmail = "", onBack = vi.fn()) {
  render(
    <NextIntlClientProvider locale="en" messages={messages}>
      <ForgotPasswordForm initialEmail={initialEmail} onBack={onBack} />
    </NextIntlClientProvider>,
  );
  return onBack;
}

// Each test starts without the 60-second wait a previous send left behind.
beforeEach(() => { vi.mocked(requestPasswordReset).mockReset(); window.sessionStorage.clear(); });

describe("ForgotPasswordForm", () => {
  it("starts with the email typed on the sign-in form and says the link is on its way", async () => {
    vi.mocked(requestPasswordReset).mockResolvedValue(undefined);
    renderForm("siti@example.com");
    fireEvent.click(screen.getByRole("button", { name: "Send reset link" }));
    expect(await screen.findByText("Check your email")).toBeInTheDocument();
    expect(screen.getByText(/If siti@example.com belongs to an admin account/)).toBeInTheDocument();
    expect(requestPasswordReset).toHaveBeenCalledWith("siti@example.com");
  });

  it("does not send to an address that is not an email", () => {
    renderForm("siti");
    fireEvent.click(screen.getByRole("button", { name: "Send reset link" }));
    expect(screen.getByText("Enter a valid email address.")).toBeInTheDocument();
    expect(requestPasswordReset).not.toHaveBeenCalled();
  });

  it("explains when Firebase refuses for too many attempts", async () => {
    vi.mocked(requestPasswordReset).mockImplementation(async () => { throw new FirebaseError("auth/too-many-requests", "slow down"); });
    renderForm("siti@example.com");
    fireEvent.click(screen.getByRole("button", { name: "Send reset link" }));
    expect(await screen.findByRole("alert")).toHaveTextContent("Too many attempts");
  });

  it("goes back to sign in", () => {
    const onBack = renderForm();
    fireEvent.click(screen.getByRole("button", { name: "Back to sign in" }));
    expect(onBack).toHaveBeenCalled();
  });

  it("waits a minute before another reset email to the same address", async () => {
    vi.mocked(requestPasswordReset).mockResolvedValue(undefined);
    renderForm("siti@example.com");
    fireEvent.click(screen.getByRole("button", { name: "Send reset link" }));
    expect(await screen.findByText("Check your email")).toBeInTheDocument();
    cleanup();
    renderForm("siti@example.com");
    expect(screen.getByRole("button", { name: /Send reset link \((60|59)s\)/ })).toBeDisabled();
  });
});
