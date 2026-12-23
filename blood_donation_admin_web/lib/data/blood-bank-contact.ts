import { doc, type DocumentData } from "firebase/firestore";
import { firestore } from "@/lib/firebase/client";
import { saveLogged } from "./audit-log";

/**
 * How donors reach the blood bank (settings/contact), shown on the donor app's
 * Help page and in its privacy notice. Kept apart from settings/console as
 * anyone may read it, signed in or not.
 */
export interface BloodBankContact {
  phone: string;
  email: string;
  /** Office hours in English and in Malay. */
  hoursEn: string;
  hoursMs: string;
}

export const CONTACT_FIELDS: (keyof BloodBankContact)[] = ["phone", "email", "hoursEn", "hoursMs"];

export function contactFromDoc(data: DocumentData | null | undefined): BloodBankContact {
  const text = (k: keyof BloodBankContact) => (typeof data?.[k] === "string" ? (data[k] as string) : "");
  return { phone: text("phone"), email: text("email"), hoursEn: text("hoursEn"), hoursMs: text("hoursMs") };
}

/** What is wrong with a phone number, or null; it may be left empty. */
export function phoneProblem(text: string): string | null {
  const phone = text.trim();
  const digits = phone.replace(/\D/g, "").length;
  return phone && (!/^\+?[\d\s()-]+$/.test(phone) || digits < 8 || digits > 15) ? "Enter one phone number, e.g. 03-2613 2688." : null;
}

/** What is wrong with each field, by name; empty when it can be saved. Fields may be left empty. */
export function contactProblems(c: BloodBankContact): Partial<Record<keyof BloodBankContact, string>> {
  const found: Partial<Record<keyof BloodBankContact, string>> = {};
  const phone = phoneProblem(c.phone);
  if (phone) found.phone = phone;
  if (c.email.trim() && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(c.email.trim())) found.email = "Enter an email address such as info@hospital.gov.my.";
  if (!!c.hoursEn.trim() !== !!c.hoursMs.trim()) found[c.hoursEn.trim() ? "hoursMs" : "hoursEn"] = "Fill in the office hours in both languages.";
  return found;
}

/** Saves the contact details with their activity-log entry; super admins only (see firestore.rules). */
export async function saveContact(next: BloodBankContact, previous: BloodBankContact): Promise<void> {
  const clean = Object.fromEntries(CONTACT_FIELDS.map((k) => [k, next[k].trim()])) as unknown as BloodBankContact;
  if (Object.keys(contactProblems(clean)).length > 0) throw new Error("Check the contact details.");
  await saveLogged(doc(firestore, "settings", "contact"), { ...clean }, {
    action: "settings.contact", targetType: "settings", targetId: "contact", targetLabel: "Blood bank contact details",
    before: { ...previous }, after: { ...clean },
  }, "set");
}
