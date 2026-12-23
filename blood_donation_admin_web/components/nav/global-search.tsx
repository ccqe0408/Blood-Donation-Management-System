"use client";
import { useEffect, useMemo, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import { collection, getDocs } from "firebase/firestore";
import { Search } from "lucide-react";
import { firestore } from "@/lib/firebase/client";
import { donorFromDoc } from "@/lib/data/donors";
import { donationFromDoc, donationNumbers } from "@/lib/data/donations";
import { appealFromDoc, appealNumbers } from "@/lib/data/appeals";
import { eventFromDoc, eventNumbers } from "@/lib/data/events";
import { searchAll, type SearchItem } from "@/lib/data/global-search";
import { formatDate } from "@/lib/utils/format";
import { friendlyError } from "@/lib/utils/errors";
import { cn } from "@/lib/utils/cn";

/** Loads everything the search box can find, once per opening. */
async function loadItems(): Promise<SearchItem[]> {
  const [users, records, appeals, events] = await Promise.all([
    getDocs(collection(firestore, "users")),
    getDocs(collection(firestore, "donationRecords")),
    getDocs(collection(firestore, "emergencyAppeals")),
    getDocs(collection(firestore, "events")),
  ]);
  const donors = users.docs.map((d) => donorFromDoc(d.id, d.data()));
  const names = new Map(donors.map((d) => [d.id, { fullName: d.fullName, bloodNo: d.bloodNo }]));
  const donations = records.docs.map((d) => donationFromDoc(d.id, d.data(), names));
  const appealList = appeals.docs.map((d) => appealFromDoc(d.id, d.data()));
  const eventList = events.docs.map((d) => eventFromDoc(d.id, d.data()));
  const donNo = donationNumbers(donations);
  const aplNo = appealNumbers(appealList);
  const evtNo = eventNumbers(eventList);
  return [
    ...donors.map((d): SearchItem => ({
      kind: "donor", id: d.id, title: d.fullName || d.bloodNo, detail: [d.bloodNo, d.bloodType].filter(Boolean).join(" · "),
      href: `/donors/view?id=${d.id}`, numbers: [d.bloodNo], icPassport: d.icPassport,
    })),
    ...donations.map((r): SearchItem => ({
      kind: "donation", id: r.id, title: donNo.get(r.id) ?? r.id, detail: `${r.donorName} · ${formatDate(r.donationDate)}${r.status === "cancelled" ? " · Cancelled" : ""}`,
      href: `/donations?record=${r.id}`, numbers: [donNo.get(r.id) ?? "", r.bagNo ?? ""],
    })),
    ...appealList.map((a): SearchItem => ({
      kind: "appeal", id: a.id, title: `${aplNo.get(a.id) ?? ""} · ${a.bloodType} · ${a.hospital}`, detail: formatDate(a.createdAt),
      href: `/emergency/view?id=${a.id}`, numbers: [aplNo.get(a.id) ?? ""],
    })),
    ...eventList.map((e): SearchItem => ({
      kind: "event", id: e.id, title: `${evtNo.get(e.id) ?? ""} · ${e.name}`, detail: `${formatDate(e.startTime)}${e.voided ? " · Voided" : e.status === "cancelled" ? " · Cancelled" : ""}`,
      href: `/events/view?id=${e.id}`, numbers: [evtNo.get(e.id) ?? ""],
    })),
  ];
}

/**
 * Search across the console (Ctrl + K, or ⌘ K): donors, donation records,
 * appeals and events, grouped, each opening its page.
 */
export function GlobalSearch() {
  const router = useRouter();
  const [open, setOpen] = useState(false);
  const [query, setQuery] = useState("");
  const [items, setItems] = useState<SearchItem[] | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [active, setActive] = useState(0);
  const input = useRef<HTMLInputElement>(null);

  function openSearch() {
    setError(null);
    setOpen(true);
  }

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === "k") {
        e.preventDefault();
        openSearch();
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  useEffect(() => {
    if (!open) return;
    input.current?.focus();
    let live = true;
    loadItems().then((all) => { if (live) setItems(all); }, (e) => { if (live) setError(friendlyError(e, "Could not load search.")); });
    return () => { live = false; };
  }, [open]);

  const groups = useMemo(() => (items ? searchAll(items, query) : []), [items, query]);
  const flat = groups.flatMap((g) => g.items);

  function close() {
    setOpen(false);
    setQuery("");
    setActive(0);
  }
  function go(item: SearchItem) {
    close();
    router.push(item.href);
  }
  function onKeyDown(e: React.KeyboardEvent) {
    if (e.key === "Escape") close();
    else if (e.key === "ArrowDown") { e.preventDefault(); setActive((i) => Math.min(i + 1, flat.length - 1)); }
    else if (e.key === "ArrowUp") { e.preventDefault(); setActive((i) => Math.max(i - 1, 0)); }
    else if (e.key === "Enter" && flat[active]) { e.preventDefault(); go(flat[active]); }
  }

  return (
    <>
      <button
        type="button"
        onClick={openSearch}
        className="flex h-9 w-full max-w-sm items-center gap-2 rounded-lg border border-input bg-card px-3 text-sm text-muted-foreground shadow-[0_1px_2px_rgba(17,17,19,0.04)] hover:bg-secondary"
      >
        <Search className="h-4 w-4 shrink-0" aria-hidden />
        <span className="flex-1 truncate text-left">Search donors, records, appeals, events</span>
        <kbd className="hidden rounded border bg-background px-1.5 text-[11px] font-medium sm:inline">Ctrl K</kbd>
      </button>

      {open && (
        <div className="fixed inset-0 z-50 flex items-start justify-center bg-black/40 p-4 pt-[12vh]" onMouseDown={close}>
          <div
            role="dialog"
            aria-modal="true"
            aria-label="Search the console"
            className="w-full max-w-xl overflow-hidden rounded-xl border bg-card shadow-2xl"
            onMouseDown={(e) => e.stopPropagation()}
          >
            <div className="flex items-center gap-2 border-b px-4">
              <Search className="h-4 w-4 shrink-0 text-muted-foreground" aria-hidden />
              <input
                ref={input}
                value={query}
                onChange={(e) => { setQuery(e.target.value); setActive(0); }}
                onKeyDown={onKeyDown}
                placeholder="Name, IC last 4, BD-, DON-, APL-, EVT-"
                aria-label="Search"
                className="h-12 flex-1 bg-transparent text-sm outline-none"
              />
              <kbd className="rounded border bg-background px-1.5 text-[11px] text-muted-foreground">Esc</kbd>
            </div>
            <div className="max-h-[60vh] overflow-y-auto p-2" role="listbox" aria-label="Results">
              {error && <p className="px-3 py-6 text-center text-sm text-destructive">{error}</p>}
              {!error && !items && <p className="px-3 py-6 text-center text-sm text-muted-foreground">Loading…</p>}
              {!error && items && query.trim().length < 2 && (
                <p className="px-3 py-6 text-center text-sm text-muted-foreground">Type at least 2 characters.</p>
              )}
              {!error && items && query.trim().length >= 2 && groups.length === 0 && (
                <p className="px-3 py-6 text-center text-sm text-muted-foreground">Nothing matches “{query.trim()}”.</p>
              )}
              {groups.map((g) => (
                <div key={g.kind} className="pb-1">
                  <p className="px-3 pb-1 pt-2 text-xs font-medium text-muted-foreground">{g.label}</p>
                  {g.items.map((item) => {
                    const index = flat.indexOf(item);
                    return (
                      <button
                        key={`${item.kind}-${item.id}`}
                        type="button"
                        role="option"
                        aria-selected={index === active}
                        onMouseEnter={() => setActive(index)}
                        onClick={() => go(item)}
                        className={cn("flex w-full items-baseline justify-between gap-3 rounded-md px-3 py-2 text-left text-sm", index === active && "bg-secondary")}
                      >
                        <span className="truncate font-medium">{item.title}</span>
                        <span className="shrink-0 text-xs text-muted-foreground">{item.detail}</span>
                      </button>
                    );
                  })}
                </div>
              ))}
            </div>
          </div>
        </div>
      )}
    </>
  );
}
