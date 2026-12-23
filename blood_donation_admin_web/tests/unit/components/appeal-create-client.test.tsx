import { describe, it, expect, vi, beforeEach } from "vitest";
import { fireEvent, render, screen, waitFor } from "@testing-library/react";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { AppealCreateClient, lastBankContact, previousBloodBanks } from "@/components/emergency/appeal-create-client";
import { createAppeals, planAppealAlerts, type AppealRecord } from "@/lib/data/appeals";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));
vi.mock("firebase/firestore");
vi.mock("@/lib/hooks/use-firestore-query");
vi.mock("@/lib/auth/session", () => ({ useRequireAdmin: () => ({ id: "admin-1", role: "admin" }) }));
const push = vi.fn();
vi.mock("next/navigation", () => ({ useRouter: () => ({ push }), useSearchParams: () => new URLSearchParams() }));
vi.mock("next/dynamic", () => ({ default: () => () => null }));
vi.mock("@/lib/data/appeals", async (original) => ({
  ...(await original<typeof import("@/lib/data/appeals")>()),
  planAppealAlerts: vi.fn(async () => new Map([["d1", ["A+"]], ["d2", ["A+", "O-"]]])),
  createAppeals: vi.fn(async () => ["n1", "n2"]),
}));

const future = new Date(Date.now() + 5 * 86_400_000).toISOString();

function appeal(over: Partial<AppealRecord>): AppealRecord {
  return {
    id: "a1", hospital: "Hospital Selayang", bloodType: "O-", compatibleBloodTypes: ["O-"], hospitalAddress: "Lebuhraya Selayang-Kepong, 68100 Batu Caves, Selangor",
    location: { lat: 3.24, lng: 101.64 }, unitsNeeded: 10, unitsCollected: 0, pledgeCount: 0, urgency: "high", appealType: "emergency",
    description: null, expiredAt: future, status: "active", createdBy: "x", ownerId: "x", createdAt: "2026-12-01T00:00:00.000Z", closedAt: null, alertCount: 1, lastAlertAt: "2026-12-01T00:00:00.000Z", urgencyRaisedAt: null, edits: [], ...over,
  };
}

beforeEach(() => {
  vi.clearAllMocks();
  vi.mocked(useFirestoreQuery).mockReturnValue({ data: [appeal({})], loading: false, error: null });
});

describe("previousBloodBanks", () => {
  it("lists each blood bank once, newest first, whatever its case", () => {
    const banks = previousBloodBanks([
      appeal({ id: "a", hospital: "COLUMBIA Asia", createdAt: "2026-11-01T00:00:00.000Z" }),
      appeal({ id: "b", hospital: "Columbia  asia", createdAt: "2026-12-01T00:00:00.000Z" }),
      appeal({ id: "c", hospital: "HKL", createdAt: "2026-10-01T00:00:00.000Z" }),
    ]);
    expect(banks.map((b) => b.name)).toEqual(["Columbia asia", "HKL"]);
  });
});

describe("lastBankContact", () => {
  it("uses the newest appeal of that blood bank that has a phone or hours", () => {
    const list = [
      appeal({ id: "a", bankPhone: "03-1111 1111", createdAt: "2026-10-01T00:00:00.000Z" }),
      appeal({ id: "b", bankPhone: "03-2222 2222", hoursEn: "Daily", createdAt: "2026-11-01T00:00:00.000Z" }),
      appeal({ id: "c", createdAt: "2026-12-01T00:00:00.000Z" }),
    ];
    expect(lastBankContact(list, "hospital  selayang")).toEqual({ bankPhone: "03-2222 2222", hoursEn: "Daily", hoursMs: "" });
    expect(lastBankContact(list, "HKL")).toEqual({ bankPhone: "", hoursEn: "", hoursMs: "" });
  });
});

describe("Blood bank phone and hours", () => {
  const phone = () => screen.getByRole("textbox", { name: /Blood bank phone/ });
  const hospital = () => screen.getByRole("textbox", { name: "Blood bank / hospital" });
  const type = (v: string) => { fireEvent.change(hospital(), { target: { value: v } }); fireEvent.blur(hospital()); };
  beforeEach(() => {
    vi.mocked(useFirestoreQuery).mockReturnValue({ data: [appeal({ bankPhone: "03-6126 3333", hoursEn: "Mon to Fri, 8 am to 5 pm" })], loading: false, error: null });
  });

  it("fills in the last ones for the same blood bank and saves them with the appeal", async () => {
    render(<AppealCreateClient initialBloodTypes={["A+"]} />);
    fireEvent.change(screen.getByRole("spinbutton", { name: "Units needed for A+" }), { target: { value: "5" } });
    fireEvent.change(screen.getByRole("combobox", { name: "Blood bank used before" }), { target: { value: "0" } });
    expect(phone()).toHaveValue("03-6126 3333");
    fireEvent.change(screen.getByRole("textbox", { name: /hours, Malay/ }), { target: { value: " Isnin hingga Jumaat " } });
    fireEvent.click(screen.getByRole("button", { name: "Review and send" }));
    expect(await screen.findByRole("dialog")).toHaveTextContent("03-6126 3333");
    fireEvent.click(screen.getByRole("button", { name: "Confirm and send" }));
    await waitFor(() => expect(createAppeals).toHaveBeenCalled());
    expect(vi.mocked(createAppeals).mock.calls[0][0]).toEqual(expect.objectContaining({
      bankPhone: "03-6126 3333", hoursEn: "Mon to Fri, 8 am to 5 pm", hoursMs: "Isnin hingga Jumaat",
    }));
  });

  it("follows a typed blood bank, but keeps what the admin typed", () => {
    render(<AppealCreateClient initialBloodTypes={[]} />);
    type("Hospital Selayang");
    expect(phone()).toHaveValue("03-6126 3333");
    type("Hospital Klang");
    expect(phone()).toHaveValue("");
    fireEvent.change(phone(), { target: { value: "03-3375 7000" } });
    type("Hospital Selayang");
    expect(phone()).toHaveValue("03-3375 7000");
  });

  it("asks for a real phone number, and English hours when there are Malay ones", () => {
    render(<AppealCreateClient initialBloodTypes={[]} />);
    fireEvent.change(phone(), { target: { value: "12" } });
    fireEvent.change(screen.getByRole("textbox", { name: /hours, Malay/ }), { target: { value: "Setiap hari" } });
    fireEvent.click(screen.getByRole("button", { name: "Review and send" }));
    expect(screen.getByText("Enter one phone number, e.g. 03-2613 2688.")).toBeInTheDocument();
    expect(screen.getByText("Fill in the English hours too.")).toBeInTheDocument();
  });
});

describe("New appeal page", () => {
  it("preselects the blood types and urgency from a low-stock alert", () => {
    render(<AppealCreateClient initialBloodTypes={["A+", "O-"]} initialAppealType="low_inventory" initialStock="low" />);
    expect(screen.getByRole("combobox", { name: "Blood type 1" })).toHaveValue("A+");
    expect(screen.getByRole("combobox", { name: "Blood type 2" })).toHaveValue("O-");
    expect(screen.getByRole("radio", { name: /^Critical/ })).toHaveAttribute("aria-checked", "true");
  });

  it("follows the appeal type until the admin picks an urgency", () => {
    render(<AppealCreateClient initialBloodTypes={[]} initialAppealType="low_inventory" />);
    expect(screen.getByRole("radio", { name: /^Urgent/ })).toHaveAttribute("aria-checked", "true");
    fireEvent.click(screen.getByRole("radio", { name: "Emergency" }));
    expect(screen.getByRole("radio", { name: /^Critical/ })).toHaveAttribute("aria-checked", "true");
    fireEvent.click(screen.getByRole("radio", { name: /^Normal/ }));
    fireEvent.click(screen.getByRole("radio", { name: "Low inventory" }));
    expect(screen.getByRole("radio", { name: /^Normal/ })).toHaveAttribute("aria-checked", "true");
  });

  it("adds a template line to the notes", () => {
    render(<AppealCreateClient initialBloodTypes={[]} />);
    fireEvent.click(screen.getByRole("button", { name: "Parking / directions" }));
    expect(screen.getByRole("textbox", { name: /Notes for donors/ })).toHaveValue("Parking / directions: [ ]");
  });

  it("fills the blood bank from one used before, then reviews before sending", async () => {
    render(<AppealCreateClient initialBloodTypes={["A+"]} />);
    fireEvent.click(screen.getByRole("button", { name: "Add blood type" }));
    fireEvent.change(screen.getByRole("combobox", { name: "Blood type 2" }), { target: { value: "O-" } });
    fireEvent.change(screen.getByRole("spinbutton", { name: "Units needed for A+" }), { target: { value: "5" } });
    fireEvent.change(screen.getByRole("spinbutton", { name: "Units needed for O-" }), { target: { value: "3" } });
    fireEvent.change(screen.getByRole("combobox", { name: "Blood bank used before" }), { target: { value: "0" } });
    expect(screen.getByRole("textbox", { name: "Blood bank / hospital" })).toHaveValue("Hospital Selayang");
    expect(screen.getByRole("textbox", { name: "Address" })).toHaveValue("Lebuhraya Selayang-Kepong");
    expect(screen.getByRole("combobox", { name: "State" })).toHaveValue("Selangor");
    expect(screen.getByRole("combobox", { name: "City" })).toHaveValue("Batu Caves");
    expect(screen.getByRole("combobox", { name: "Postcode" })).toHaveValue("68100");

    fireEvent.click(screen.getByRole("button", { name: "Review and send" }));

    const dialog = await screen.findByRole("dialog");
    expect(planAppealAlerts).toHaveBeenCalledWith(["A+", "O-"], { lat: 3.24, lng: 101.64 });
    expect(dialog).toHaveTextContent("Create 2 appeals?");
    expect(dialog).toHaveTextContent("About 2 donors will be notified.");
    // Hospital Selayang already has an active O- appeal.
    expect(dialog).toHaveTextContent("Hospital Selayang already has an active O- appeal (APL-2026-0001).");
    expect(createAppeals).not.toHaveBeenCalled();

    fireEvent.click(screen.getByRole("button", { name: "Confirm and send" }));
    await waitFor(() => expect(push).toHaveBeenCalledWith("/emergency?tab=active"));
    expect(vi.mocked(createAppeals).mock.calls[0][0]).toEqual(expect.objectContaining({
      hospital: "Hospital Selayang", lines: [{ bloodType: "A+", unitsNeeded: 5 }, { bloodType: "O-", unitsNeeded: 3 }],
      hospitalAddress: "Lebuhraya Selayang-Kepong, 68100 Batu Caves, Selangor", state: "Selangor", city: "Batu Caves", postcode: "68100",
    }));
  });

  it("goes back to the form without sending", async () => {
    render(<AppealCreateClient initialBloodTypes={["A+"]} />);
    fireEvent.change(screen.getByRole("spinbutton", { name: "Units needed for A+" }), { target: { value: "5" } });
    fireEvent.change(screen.getByRole("combobox", { name: "Blood bank used before" }), { target: { value: "0" } });
    fireEvent.click(screen.getByRole("button", { name: "Review and send" }));
    await screen.findByRole("dialog");
    fireEvent.click(screen.getByRole("button", { name: "Back to edit" }));
    expect(screen.queryByRole("dialog")).not.toBeInTheDocument();
    expect(createAppeals).not.toHaveBeenCalled();
  });
});

describe("New appeal form errors", () => {
  it("marks every field that needs changing at once", () => {
    render(<AppealCreateClient initialBloodTypes={[]} />);
    fireEvent.click(screen.getByRole("button", { name: "Add blood type" }));
    fireEvent.click(screen.getByRole("button", { name: "Review and send" }));

    expect(screen.getByRole("alert")).toHaveTextContent("10 fields need changing.");
    expect(screen.getAllByText("Choose a blood type.")).toHaveLength(2);
    expect(screen.getAllByText("Enter a whole number of units from 1 to 500.")).toHaveLength(2);
    expect(screen.getByText("Enter the blood bank or hospital.")).toBeInTheDocument();
    expect(screen.getByRole("combobox", { name: "Blood type 1" })).toHaveFocus();
    expect(planAppealAlerts).not.toHaveBeenCalled();

    fireEvent.change(screen.getByRole("textbox", { name: "Blood bank / hospital" }), { target: { value: "HKL" } });
    expect(screen.queryByText("Enter the blood bank or hospital.")).not.toBeInTheDocument();
    expect(screen.getByRole("alert")).toHaveTextContent("9 fields need changing.");
    expect(screen.getByText("Choose the state.")).toBeInTheDocument();
    expect(screen.getByRole("combobox", { name: "City" })).toBeDisabled();

    // Choosing a state lists only its cities; a city lists only its postcodes.
    fireEvent.change(screen.getByRole("combobox", { name: "State" }), { target: { value: "Johor" } });
    const cities = Array.from(screen.getByRole("combobox", { name: "City" }).querySelectorAll("option")).map((o) => o.textContent);
    expect(cities).toContain("Kulai");
    expect(cities).not.toContain("Shah Alam");
    fireEvent.change(screen.getByRole("combobox", { name: "City" }), { target: { value: "Kulai" } });
    const codes = Array.from(screen.getByRole("combobox", { name: "Postcode" }).querySelectorAll("option")).map((o) => o.value).filter(Boolean);
    expect(codes.every((c) => c.startsWith("81"))).toBe(true);
    expect(codes).toEqual(["81000", "81010", "81020", "81030", "81040", "81050"]);
    // Choosing the state cleared the "choose the state first" errors under city and postcode.
    expect(screen.getByRole("alert")).toHaveTextContent("6 fields need changing.");
  });
});
