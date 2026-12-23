"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useTranslations } from "next-intl";
import { useEffect, useMemo, useRef, useState } from "react";
import { signOut } from "firebase/auth";
import { collection, query, where } from "firebase/firestore";
import { firebaseAuth, firestore } from "@/lib/firebase/client";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { appealFromDoc, countActive } from "@/lib/data/appeals";
import { useAuth } from "@/lib/auth/session";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils/cn";
import { useMobileNav } from "@/components/nav/mobile-nav";
import { CalendarDays, ChevronsUpDown, History, Droplet, FileText, FlaskConical, KeyRound, LayoutGrid, LogOut, BarChart3, X, ShieldCheck, UserRound, Users, type LucideIcon } from "lucide-react";
import { ROLE_LABELS } from "@/lib/models/admin";
import { donorFromDoc } from "@/lib/data/donors";
import { pendingLabResults } from "@/lib/data/lab-results";
import { openReportsQuery, reportFromDoc } from "@/lib/data/donation-reports";
import { donationFromDoc } from "@/lib/data/donations";

type NavItem = { href: string; label?: string; labelKey?: "dashboard"; icon: LucideIcon; superAdminOnly?: boolean };

// The two pages everyone starts from sit on top without a heading; then the
// day-to-day work, and the super admin's own section. My Profile is in the
// account menu at the bottom.
const NAV_GROUPS: { label: string | null; items: NavItem[] }[] = [
  {
    label: null,
    items: [
      { href: "/", labelKey: "dashboard", icon: LayoutGrid },
      { href: "/reports", label: "Reports", icon: BarChart3 },
    ],
  },
  {
    label: "Operations",
    items: [
      { href: "/events", label: "Events", icon: CalendarDays },
      { href: "/emergency", label: "Appeals", icon: Droplet },
      { href: "/donations", label: "Donation Records", icon: FileText },
      { href: "/lab-results", label: "Lab Results Pending", icon: FlaskConical },
      { href: "/donors", label: "Donors", icon: Users },
    ],
  },
  {
    label: "Administration",
    items: [
      { href: "/admins", label: "Admin Management", icon: ShieldCheck, superAdminOnly: true },
      { href: "/activity", label: "Activity Log", icon: History, superAdminOnly: true },
    ],
  },
];

/** Pages reached from the account menu rather than the sidebar. */
const OTHER_PAGES: { href: string; label: string }[] = [{ href: "/profile", label: "My Profile" }, { href: "/activity", label: "My Activity" }];

/** The nav item a path belongs to, for the top bar's path. */
export function navItemFor(pathname: string): { href: string; label: string } | null {
  for (const g of NAV_GROUPS) {
    for (const item of g.items) {
      const match = item.href === "/" ? pathname === "/" : pathname.startsWith(item.href);
      if (match) return { href: item.href, label: item.label ?? "Dashboard" };
    }
  }
  return OTHER_PAGES.find((p) => pathname.startsWith(p.href)) ?? null;
}

function initials(name: string): string {
  return name.split(/\s+/).filter(Boolean).slice(0, 2).map((w) => w[0]!.toUpperCase()).join("") || "?";
}

export function Sidebar() {
  const t = useTranslations("nav");
  const auth = useAuth();
  const pathname = usePathname();
  // A live count of appeals still asking donors to come.
  const openQuery = useMemo(() => query(collection(firestore, "emergencyAppeals"), where("status", "==", "active")), []);
  const open = useFirestoreQuery(openQuery, (d) => appealFromDoc(d.id, d.data()));
  const activeAppeals = countActive(open.data);
  const labWaiting = useLabWaiting();
  const reportsQuery = useMemo(() => openReportsQuery(), []);
  const openReports = useFirestoreQuery(reportsQuery, (d) => reportFromDoc(d.id, d.data())).data.length;

  const nav = useMobileNav();
  const allowed = (item: NavItem) => !item.superAdminOnly || (auth.status === "authenticated" && auth.admin.role === "super_admin");

  return (
    <>
    {nav.open && <div className="fixed inset-0 z-30 bg-black/40 lg:hidden" onClick={() => nav.setOpen(false)} aria-hidden />}
    <aside
      className={cn(
        "fixed inset-y-0 left-0 z-40 flex h-screen w-64 shrink-0 flex-col border-r bg-card print:hidden transition-transform duration-200 motion-reduce:transition-none lg:sticky lg:top-0 lg:z-auto lg:w-60 lg:translate-x-0",
        nav.open ? "translate-x-0 shadow-xl" : "-translate-x-full",
      )}
    >
      <div className="flex h-14 items-center gap-2.5 border-b px-4">
        <span className="grid h-7 w-7 place-items-center rounded-md bg-night" aria-hidden>
          <Droplet className="h-3.5 w-3.5 fill-night-rose text-night-rose" />
        </span>
        <span className="flex-1 text-sm font-semibold tracking-[-0.01em]">Blood Bank Console</span>
        <Button variant="ghost" size="icon" className="h-8 w-8 lg:hidden" onClick={() => nav.setOpen(false)} aria-label="Close menu">
          <X />
        </Button>
      </div>
      <nav className="flex-1 overflow-y-auto px-3 py-3" aria-label="Main">
        {NAV_GROUPS.map((group) => {
          const items = group.items.filter(allowed);
          if (items.length === 0) return null;
          return (
            <div key={group.label ?? "top"} className="pb-3">
              {group.label && <p className="px-2 pb-1 pt-2 text-xs font-medium text-muted-foreground">{group.label}</p>}
              <div className="space-y-0.5">
                {items.map((item) => {
                  const isActive = item.href === "/" ? pathname === "/" : pathname.startsWith(item.href);
                  const Icon = item.icon;
                  return (
                    <Link
                      key={item.href}
                      href={item.href}
                      aria-current={isActive ? "page" : undefined}
                      className={cn(
                        "flex h-8 items-center gap-2.5 rounded-md px-2 text-sm transition-colors",
                        isActive ? "bg-secondary font-medium text-foreground" : "text-muted-foreground hover:bg-secondary/70 hover:text-foreground",
                      )}
                    >
                      <Icon className="h-4 w-4 shrink-0" strokeWidth={1.75} aria-hidden />
                      <span className="flex-1 truncate">{item.labelKey ? t(item.labelKey) : item.label}</span>
                      {item.href === "/emergency" && activeAppeals > 0 && (
                        <span title={`${activeAppeals} active appeal${activeAppeals === 1 ? "" : "s"}`} className="rounded-md bg-crimson-soft px-1.5 text-xs font-semibold leading-5 text-crimson">
                          {activeAppeals}<span className="sr-only"> active appeals</span>
                        </span>
                      )}
                      {item.href === "/donations" && openReports > 0 && (
                        <span title={`${openReports} donor report${openReports === 1 ? "" : "s"} to answer`} className="rounded-md bg-crimson-soft px-1.5 text-xs font-semibold leading-5 text-crimson">
                          {openReports}<span className="sr-only"> donor reports to answer</span>
                        </span>
                      )}
                      {item.href === "/lab-results" && labWaiting > 0 && (
                        <span title={`${labWaiting} donor${labWaiting === 1 ? "" : "s"} waiting for a lab blood type`} className="rounded-md bg-secondary px-1.5 text-xs font-semibold leading-5 text-foreground">
                          {labWaiting}<span className="sr-only"> waiting</span>
                        </span>
                      )}
                    </Link>
                  );
                })}
              </div>
            </div>
          );
        })}
      </nav>
      {auth.status === "authenticated" && <AccountMenu name={auth.admin.fullName} email={auth.admin.email} role={ROLE_LABELS[auth.admin.role]} onNavigate={() => nav.setOpen(false)} />}
    </aside>
    </>
  );
}

/** How many donors are waiting for a lab blood type, for the badge. */
function useLabWaiting(): number {
  const usersQuery = useMemo(() => collection(firestore, "users"), []);
  const recordsQuery = useMemo(() => collection(firestore, "donationRecords"), []);
  const users = useFirestoreQuery(usersQuery, (d) => donorFromDoc(d.id, d.data()));
  const records = useFirestoreQuery(recordsQuery, (d) => donationFromDoc(d.id, d.data(), new Map()));
  return useMemo(
    () => pendingLabResults(users.data, records.data).reduce((n, g) => n + g.rows.length, 0),
    [users.data, records.data],
  );
}

/**
 * The account block at the bottom of the sidebar opens a menu upwards: who is
 * signed in, My Profile, changing the password, and signing out (kept in the
 * menu so it is not pressed by mistake).
 */
function AccountMenu({ name, email, role, onNavigate }: { name: string; email: string; role: string; onNavigate: () => void }) {
  const t = useTranslations("nav");
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    if (!open) return;
    const close = (e: MouseEvent) => { if (!ref.current?.contains(e.target as Node)) setOpen(false); };
    const esc = (e: KeyboardEvent) => { if (e.key === "Escape") setOpen(false); };
    document.addEventListener("mousedown", close);
    document.addEventListener("keydown", esc);
    return () => { document.removeEventListener("mousedown", close); document.removeEventListener("keydown", esc); };
  }, [open]);
  const go = () => { setOpen(false); onNavigate(); };
  const item = "flex h-9 w-full items-center gap-2.5 rounded-md px-2.5 text-sm hover:bg-secondary";

  return (
    <div ref={ref} className="relative border-t p-2">
      {open && (
        <div role="menu" aria-label="Account" className="absolute inset-x-2 bottom-full mb-1 rounded-lg border bg-card p-1 shadow-lg">
          <div className="px-2.5 py-2">
            <p className="truncate text-sm font-medium">{name}</p>
            <p className="truncate text-xs text-muted-foreground">{email}</p>
          </div>
          <div className="my-1 border-t" />
          <Link role="menuitem" href="/profile" onClick={go} className={item}><UserRound className="h-4 w-4" aria-hidden />My Profile</Link>
          <Link role="menuitem" href="/profile#password" onClick={go} className={item}><KeyRound className="h-4 w-4" aria-hidden />Change password</Link>
          <div className="my-1 border-t" />
          <button role="menuitem" type="button" onClick={() => signOut(firebaseAuth)} className={item}><LogOut className="h-4 w-4" aria-hidden />{t("signOut")}</button>
        </div>
      )}
      <button
        type="button"
        onClick={() => setOpen((o) => !o)}
        aria-haspopup="menu"
        aria-expanded={open}
        className="flex w-full items-center gap-2.5 rounded-md p-1.5 text-left hover:bg-secondary"
      >
        <span className="grid h-8 w-8 shrink-0 place-items-center rounded-full bg-secondary text-xs font-semibold" aria-hidden>{initials(name)}</span>
        <span className="min-w-0 flex-1">
          <span className="block truncate text-sm font-medium leading-tight">{name}</span>
          <span className="block truncate text-xs text-muted-foreground">{role}</span>
        </span>
        <ChevronsUpDown className="h-4 w-4 shrink-0 text-muted-foreground" aria-hidden />
      </button>
    </div>
  );
}
