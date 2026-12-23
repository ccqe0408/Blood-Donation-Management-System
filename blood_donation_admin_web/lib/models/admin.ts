import { z } from "zod";

/**
 * super_admin: everything, and manages the admin accounts.
 * admin: the blood bank officer: events, appeals, donors, records, reports.
 * staff: on-site staff, admin app only (check-in, recording donations); they
 * cannot sign in to this console, and may change only their own records.
 */
export const AdminRole = z.enum(["admin", "super_admin", "staff"]);
export type AdminRole = z.infer<typeof AdminRole>;

export const ROLE_LABELS: Record<AdminRole, string> = {
  super_admin: "Super admin",
  admin: "Admin",
  staff: "Staff (on-site, admin app only)",
};

/** What each role can do, in a line, shown beside the role. */
export const ROLE_DESCRIPTIONS: Record<AdminRole, string> = {
  super_admin: "Everything admins can do, and manages the admin accounts: adds them, changes roles, switches accounts off.",
  admin: "Runs the blood bank's work: events, appeals, donors, donation records, lab results and reports.",
  staff: "Works on site in the admin app only: checks donors in and records donations and deferrals.",
};

/** On-site staff work in the admin app; the console is for blood bank officers. */
export function canUseConsole(role: AdminRole): boolean {
  return role !== "staff";
}

export const AdminSchema = z.object({
  id: z.string().min(1),
  fullName: z.string(),
  email: z.string().email(),
  role: AdminRole,
  createdBy: z.string().optional(),
  createdAt: z.date(),
  active: z.boolean().default(true),
});

export type Admin = z.infer<typeof AdminSchema>;
