"use client";
import { Menu } from "lucide-react";
import { useMobileNav } from "@/components/nav/mobile-nav";
import { Breadcrumb } from "@/components/nav/breadcrumb";
import { GlobalSearch } from "@/components/nav/global-search";
import { formatWeekdayDate } from "@/lib/utils/format";

/**
 * The console's top bar: the path back to the list on pages inside one,
 * search across the console (Ctrl + K), and today's date.
 */
export function TopBar() {
  const nav = useMobileNav();
  return (
    <header className="sticky top-0 z-20 flex h-14 print:hidden items-center justify-between gap-4 border-b bg-background/85 px-4 sm:px-6 backdrop-blur supports-[backdrop-filter]:bg-background/70 lg:px-8">
      <button
        type="button"
        onClick={() => nav.setOpen(true)}
        aria-label="Open menu"
        aria-expanded={nav.open}
        className="-ml-1.5 grid h-9 w-9 shrink-0 place-items-center rounded-md hover:bg-secondary lg:hidden"
      >
        <Menu className="h-5 w-5" aria-hidden />
      </button>
      <div className="flex min-w-0 flex-1 items-center gap-4">
        <Breadcrumb />
      </div>
      <div className="flex min-w-0 flex-1 justify-end sm:max-w-sm">
        <GlobalSearch />
      </div>
      <p className="hidden shrink-0 text-sm lg:block text-muted-foreground">{formatWeekdayDate(new Date())}</p>
    </header>
  );
}
