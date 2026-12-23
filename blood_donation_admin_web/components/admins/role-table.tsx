import { Check, Minus } from "lucide-react";
import { cn } from "@/lib/utils/cn";

/** What each role can do (same as the system rules note, section 5). */
const ROWS: { what: string; note?: string; staff: boolean; admin: boolean; super: boolean }[] = [
  { what: "Check donors in and record donations on site (admin app)", staff: true, admin: true, super: true },
  { what: "Sign in to this web console", staff: false, admin: true, super: true },
  { what: "Create and run events and appeals, send notices", staff: false, admin: true, super: true },
  { what: "Correct or cancel donation records they entered", note: "Staff: in the admin app", staff: true, admin: true, super: true },
  { what: "Correct or cancel anyone's donation record", staff: false, admin: false, super: true },
  { what: "Cancel deferrals they recorded", note: "Staff: in the admin app", staff: true, admin: true, super: true },
  { what: "Cancel anyone's deferral", staff: false, admin: false, super: true },
  { what: "Enter lab blood types", staff: false, admin: true, super: true },
  { what: "Donors, reports and CSV exports", staff: false, admin: true, super: true },
  { what: "Add admins, change roles, switch accounts off", staff: false, admin: false, super: true },
  { what: "See everyone's activity log", staff: false, admin: false, super: true },
];

export function RoleTable({ compact = false, highlight }: { compact?: boolean; highlight?: "staff" | "admin" | "super_admin" }) {
  const col = (role: "staff" | "admin" | "super_admin") => cn("px-3 py-2 text-center", highlight === role && "bg-secondary");
  const mark = (yes: boolean) => yes
    ? <Check className="mx-auto h-4 w-4 text-ok" aria-label="Yes" />
    : <Minus className="mx-auto h-4 w-4 text-muted-foreground/50" aria-label="No" />;
  return (
    <table className={cn("w-full border-collapse text-left", compact ? "text-xs" : "text-sm")}>
      <thead>
        <tr className="border-b text-muted-foreground">
          <th className="px-3 py-2 font-medium">Can…</th>
          <th className={cn(col("staff"), "font-medium")}>Staff</th>
          <th className={cn(col("admin"), "font-medium")}>Admin</th>
          <th className={cn(col("super_admin"), "font-medium")}>Super admin</th>
        </tr>
      </thead>
      <tbody>
        {ROWS.map((r) => (
          <tr key={r.what} className="border-b last:border-0">
            <td className="px-3 py-2">
              {r.what}
              {r.note && <span className="block text-xs text-muted-foreground">{r.note}</span>}
            </td>
            <td className={col("staff")}>{mark(r.staff)}</td>
            <td className={col("admin")}>{mark(r.admin)}</td>
            <td className={col("super_admin")}>{mark(r.super)}</td>
          </tr>
        ))}
      </tbody>
    </table>
  );
}
