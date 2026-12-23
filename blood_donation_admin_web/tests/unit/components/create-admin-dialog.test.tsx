import { describe, it, expect, vi } from "vitest";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { CreateAdminDialog, newAdminErrors } from "@/components/admins/create-admin-dialog";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: { options: {} } }));

describe("CreateAdminDialog", () => {
  it("shows every problem at once and does not invite", () => {
    const onCreate = vi.fn();
    render(<CreateAdminDialog open onCreate={onCreate} onCancel={() => {}} />);
    fireEvent.click(screen.getByRole("button", { name: "Send invitation" }));

    expect(screen.getByRole("alert")).toHaveTextContent("2 fields need changing.");
    expect(screen.getByText("Enter the admin's full name.")).toBeInTheDocument();
    expect(screen.getByText("Enter the email they will sign in with.")).toBeInTheDocument();
    expect(screen.getByLabelText("Full Name")).toHaveFocus();
    expect(onCreate).not.toHaveBeenCalled();
  });

  it("asks for no password: the new admin sets their own", async () => {
    const onCreate = vi.fn(async () => {});
    render(<CreateAdminDialog open onCreate={onCreate} onCancel={() => {}} />);
    expect(screen.queryByLabelText(/password/i)).not.toBeInTheDocument();
    fireEvent.change(screen.getByLabelText("Full Name"), { target: { value: "Siti" } });
    fireEvent.change(screen.getByLabelText("Email"), { target: { value: "siti@x.my" } });
    fireEvent.click(screen.getByRole("button", { name: "Send invitation" }));
    await waitFor(() => expect(onCreate).toHaveBeenCalledWith({ fullName: "Siti", email: "siti@x.my", role: "admin" }));
  });

  it("checks the email format and the organisation's domain when one is set", () => {
    expect(newAdminErrors({ fullName: "A", email: "a@b" }).email).toMatch("valid email");
    expect(newAdminErrors({ fullName: "A", email: "a@b.my" })).toEqual({});
    expect(newAdminErrors({ fullName: "A", email: "a@gmail.com" }, "pdn.gov.my").email).toMatch("Only @pdn.gov.my");
    expect(newAdminErrors({ fullName: "A", email: "A@PDN.gov.my" }, "pdn.gov.my")).toEqual({});
  });
});
