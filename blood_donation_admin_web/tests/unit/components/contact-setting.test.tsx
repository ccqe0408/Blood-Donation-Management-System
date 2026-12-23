import { describe, it, expect, vi, beforeEach } from "vitest";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import { saveLogged } from "@/lib/data/audit-log";
import { ContactSetting } from "@/components/admins/contact-setting";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");
vi.mock("@/lib/hooks/use-firestore-doc");
vi.mock("@/lib/data/audit-log", () => ({ saveLogged: vi.fn(async () => {}) }));

const saved = { phone: "03-2613 2688", email: "", hoursEn: "", hoursMs: "" };
beforeEach(() => {
  vi.mocked(saveLogged).mockClear();
  vi.mocked(useFirestoreDoc).mockReturnValue({ data: saved, exists: true, loading: false, error: null });
});
const type = (label: string, value: string) => fireEvent.change(screen.getByLabelText(label), { target: { value } });

describe("ContactSetting", () => {
  it("saves the trimmed details with a log entry of what they were", async () => {
    render(<ContactSetting />);
    expect(screen.getByRole("button", { name: "Save" })).toBeDisabled();
    type("Email", " info@hospital.gov.my ");
    fireEvent.click(screen.getByRole("button", { name: "Save" }));
    await waitFor(() => expect(screen.getByRole("status")).toHaveTextContent("Saved."));
    const after = { ...saved, email: "info@hospital.gov.my" };
    expect(saveLogged).toHaveBeenCalledWith(undefined, after, expect.objectContaining({ action: "settings.contact", targetId: "contact", before: saved, after }), "set");
  });

  it("points at a wrong phone number and at hours in one language only", () => {
    render(<ContactSetting />);
    type("Phone", "call us");
    type("Office hours (English)", "Mon to Fri");
    fireEvent.click(screen.getByRole("button", { name: "Save" }));
    expect(screen.getByText(/Enter one phone number/)).toBeInTheDocument();
    expect(screen.getByText("Fill in the office hours in both languages.")).toBeInTheDocument();
    expect(saveLogged).not.toHaveBeenCalled();
  });
});
