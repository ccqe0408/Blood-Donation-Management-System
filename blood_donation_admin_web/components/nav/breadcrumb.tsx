"use client";
import { createContext, useContext, useEffect, useState, type ReactNode } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { ChevronRight } from "lucide-react";
import { navItemFor } from "@/components/nav/sidebar";

/**
 * The top bar's path, shown only where it helps: on a page inside a list
 * (an appeal, an event, a donor), as "Appeals › APL-0012 · O+ · Hospital".
 * The list name links back to the list with the filters it had, which live in
 * its address (saved here as the list is used). List pages show no path; their
 * big title already says where you are.
 */
type Crumb = { label: string | null; set: (label: string | null) => void };
const CrumbContext = createContext<Crumb | null>(null);

export function CrumbProvider({ children }: { children: ReactNode }) {
  const [label, set] = useState<string | null>(null);
  return <CrumbContext.Provider value={{ label, set }}>{children}</CrumbContext.Provider>;
}

/** A page inside a list names itself for the path, e.g. "APL-0012 · O+ · Hospital Kuala Lumpur". */
export function useCrumb(label: string | null | undefined): void {
  const ctx = useContext(CrumbContext);
  const set = ctx?.set;
  useEffect(() => {
    if (!set) return;
    set(label || null);
    return () => set(null);
  }, [set, label]);
}

const listKey = (href: string) => `list-filters:${href}`;

/** Where a list page's link should go: the list as it was last filtered in this tab. */
export function listHref(href: string): string {
  if (typeof window === "undefined") return href;
  const search = window.sessionStorage.getItem(listKey(href));
  return search ? `${href}${search}` : href;
}

/** True for a page inside a list (view, edit or create), not the list itself. */
export function isInnerPage(pathname: string): boolean {
  return /\/(view|edit|create)\/?$/.test(pathname);
}

const FALLBACK: Record<string, string> = { view: "Details", edit: "Edit", create: "New" };

export function Breadcrumb() {
  const pathname = usePathname();
  const ctx = useContext(CrumbContext);
  const item = navItemFor(pathname);
  const inner = isInnerPage(pathname);
  const listPath = item?.href ?? null;

  // Remember each list's filters as it is used, so "Appeals" in the path goes back to them.
  useEffect(() => {
    if (!listPath || inner) return;
    // Only while the address is still the list's own: by the time the page is
    // left, it already shows the next page's address.
    const save = () => {
      if (window.location.pathname.replace(/\/$/, "") === listPath) window.sessionStorage.setItem(listKey(listPath), window.location.search);
    };
    save();
    // Filters change the address without a new page; check now and then while the list is open.
    const timer = window.setInterval(save, 500);
    return () => window.clearInterval(timer);
  }, [listPath, inner]);

  if (!item || !inner) return null;
  const last = pathname.replace(/\/$/, "").split("/").pop() ?? "";
  return (
    <nav aria-label="Breadcrumb" className="flex min-w-0 items-center gap-1.5 text-sm">
      <Link href={listHref(item.href)} className="shrink-0 text-muted-foreground hover:text-foreground hover:underline">{item.label}</Link>
      <ChevronRight className="h-3.5 w-3.5 shrink-0 text-muted-foreground/60" aria-hidden />
      <span className="truncate font-medium" aria-current="page">{ctx?.label ?? FALLBACK[last] ?? ""}</span>
    </nav>
  );
}
