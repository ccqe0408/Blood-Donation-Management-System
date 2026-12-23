"use client";
import { useMemo, useState } from "react";
import dynamic from "next/dynamic";
import Link from "next/link";
import { useRouter, useSearchParams } from "next/navigation";
import { collection, doc, query, where } from "firebase/firestore";
import { ExternalLink } from "lucide-react";
import { firestore } from "@/lib/firebase/client";
import { useFirestoreDoc } from "@/lib/hooks/use-firestore-doc";
import { useFirestoreQuery } from "@/lib/hooks/use-firestore-query";
import { toIso } from "@/lib/data/convert";
import { donationFromDoc } from "@/lib/data/donations";
import { cancelEvent, derivedStatus, eventFromDoc, eventNumbers, unvoidEvent, voidEvent, voidProblem, type EventStatus } from "@/lib/data/events";
import { ReasonDialog } from "@/components/ui/reason-dialog";
import { NoticesSentCard } from "@/components/notices/notices-sent-card";
import { canCancelDeferral, cancelDeferral, deferralFromDoc, type DeferralRecord } from "@/lib/data/deferrals";
import { useRequireAdmin } from "@/lib/auth/session";
import { checkInFromDoc, onSiteSummary, type OnSiteState } from "@/lib/data/on-site";
import { Button } from "@/components/ui/button";
import { ConfirmDialog } from "@/components/ui/confirm-dialog";
import { PageBody, PageHeader, StatusBadge, table } from "@/components/ui/page-header";
import { formatDate, formatDateTime, formatTime, formatWeekdayDate } from "@/lib/utils/format";
import { friendlyError } from "@/lib/utils/errors";
import { cn } from "@/lib/utils/cn";
import { useCrumb } from "@/components/nav/breadcrumb";
import { OwnerField } from "@/components/ui/owner-field";

const EventMap = dynamic(() => import("@/components/events/event-map").then((m) => m.EventMap), { ssr: false });

const card = "rounded-xl border bg-card shadow-[0_1px_2px_rgba(17,17,19,0.04)]";

const STATUS: Record<EventStatus, { label: string; tone: "ok" | "info" | "muted" }> = {
  upcoming: { label: "Upcoming", tone: "info" },
  ongoing: { label: "Ongoing", tone: "ok" },
  completed: { label: "Completed", tone: "muted" },
  cancelled: { label: "Cancelled", tone: "muted" },
  voided: { label: "Voided", tone: "muted" },
};

/** A titled card; `meta` sits beside the title in muted text, `aside` on the right. */
function Section({ title, meta, aside, children, className }: {
  title: string;
  meta?: React.ReactNode;
  aside?: React.ReactNode;
  children: React.ReactNode;
  className?: string;
}) {
  return (
    <section className={cn(card, "overflow-hidden", className)}>
      <header className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 border-b px-5 py-3.5">
        <h2 className="text-sm font-semibold">
          {title}
          {meta !== undefined && <> <span className="font-normal text-muted-foreground">{meta}</span></>}
        </h2>
        {aside && <div className="text-xs text-muted-foreground">{aside}</div>}
      </header>
      {children}
    </section>
  );
}

/** One figure in the on-site strip; the dot carries the same colour as the donors' badges. */
function Figure({ label, value, dot }: { label: string; value: number; dot: string }) {
  return (
    <div className="px-5 py-4">
      <p className="flex items-center gap-1.5 text-xs text-muted-foreground">
        <span className={cn("h-1.5 w-1.5 rounded-full", dot)} aria-hidden />
        {label}
      </p>
      <p className="mt-1 text-[28px] font-semibold leading-none tracking-[-0.02em] tabular-nums">{value}</p>
    </div>
  );
}

/** How a booked donor's day went; "Did not come" only once the event is over. */
function StateBadge({ state, ended }: { state: OnSiteState; ended: boolean }) {
  if (state === "not_arrived") return ended ? <StatusBadge tone="muted">Did not come</StatusBadge> : <span className="text-muted-foreground">—</span>;
  if (state === "donated") return <StatusBadge tone="ok">Donated</StatusBadge>;
  if (state === "deferred") return <StatusBadge tone="wait">Deferred</StatusBadge>;
  return <StatusBadge tone="info">Arrived</StatusBadge>;
}

/** A label above its value in the details column. */
function Fact({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <div className="space-y-1 px-5 py-3.5">
      <p className="text-xs text-muted-foreground">{label}</p>
      <div className="text-sm">{children}</div>
    </div>
  );
}

/**
 * `notice` is "not-notified" when the page is opened right after a save whose
 * notification to donors failed.
 */
export function EventDetailClient({ id, notice }: { id: string | null; notice?: string | null }) {
  const router = useRouter();
  const ref = useMemo(() => (id ? doc(firestore, "events", id) : null), [id]);
  const { data: event, loading, error } = useFirestoreDoc(ref, (snap) => eventFromDoc(snap.id, snap.data()!));
  const allEventsQuery = useMemo(() => collection(firestore, "events"), []);
  const allEvents = useFirestoreQuery(allEventsQuery, (d) => eventFromDoc(d.id, d.data()));
  const number = useMemo(() => (id ? eventNumbers(allEvents.data).get(id) : undefined), [allEvents.data, id]);
  const bookingsQuery = useMemo(
    () => (id ? query(collection(firestore, "bookings"), where("eventId", "==", id)) : null),
    [id],
  );
  const recordsQuery = useMemo(
    () => (id ? query(collection(firestore, "donationRecords"), where("eventId", "==", id)) : null),
    [id],
  );
  const usersQuery = useMemo(() => collection(firestore, "users"), []);
  const bookings = useFirestoreQuery(bookingsQuery, (d) => ({ id: d.id, data: d.data() }));
  const records = useFirestoreQuery(recordsQuery, (d) => ({ id: d.id, data: d.data() }));
  const users = useFirestoreQuery(
    usersQuery,
    (d) => [d.id, { fullName: d.data().fullName ?? "", bloodNo: d.data().bloodNo ?? "" }] as const,
  );
  const checkInsQuery = useMemo(
    () => (id ? query(collection(firestore, "checkIns"), where("eventId", "==", id)) : null),
    [id],
  );
  const deferralsQuery = useMemo(
    () => (id ? query(collection(firestore, "deferrals"), where("eventId", "==", id)) : null),
    [id],
  );
  const checkIns = useFirestoreQuery(checkInsQuery, (d) => checkInFromDoc(d.data()));
  const deferralRows = useFirestoreQuery(deferralsQuery, (d) => deferralFromDoc(d.id, d.data()));
  const deferrals = useMemo(() => deferralRows.data.filter((d) => d.status === "active"), [deferralRows.data]);
  const donorsById = useMemo(() => new Map(users.data), [users.data]);
  const booked = useMemo(
    () => bookings.data
      .filter((b) => b.data.status === "booked")
      .map((b) => ({
        id: b.id,
        donor: donorsById.get(b.data.userId),
        userId: b.data.userId as string,
        bookedAt: toIso(b.data.bookedAt),
      }))
      .sort((a, b) => (a.bookedAt ?? "").localeCompare(b.bookedAt ?? "")),
    [bookings.data, donorsById],
  );
  const cancelledBookings = bookings.data.length - booked.length;
  const donations = useMemo(
    () => records.data
      .map((r) => donationFromDoc(r.id, r.data, donorsById))
      .filter((d) => d.status !== "cancelled")
      .sort((a, b) => a.donationDate.localeCompare(b.donationDate)),
    [records.data, donorsById],
  );
  const donatedMl = donations.reduce((sum, d) => sum + d.volumeMl, 0);
  const summary = useMemo(() => onSiteSummary({
    bookedUserIds: new Set(booked.map((b) => b.userId)),
    checkIns: checkIns.data,
    donatedUserIds: new Set(donations.map((d) => d.userId)),
    deferredUserIds: new Set(deferrals.map((d) => d.userId)),
  }), [booked, checkIns.data, donations, deferrals]);
  const me = useRequireAdmin();
  const [confirmingCancel, setConfirmingCancel] = useState(false);
  const [voiding, setVoiding] = useState<"void" | "unvoid" | null>(null);
  const [cancellingDeferral, setCancellingDeferral] = useState<DeferralRecord | null>(null);
  const [actionError, setActionError] = useState<string | null>(null);

  useCrumb(event ? [number, event.name].filter(Boolean).join(" · ") : null);

  if (loading) return <div className="p-8 text-muted-foreground">Loading…</div>;
  if (error) return <div className="p-8 text-destructive">Could not load the event: {friendlyError(error)}</div>;
  if (!event) {
    return <div className="p-8 text-muted-foreground">Event not found</div>;
  }

  const status = derivedStatus(event);
  const isVoided = event.voided === true;
  const isCancelled = event.status === "cancelled" && !isVoided;
  // Only an event nobody booked or donated at can be voided; otherwise it is cancelled, so people are told.
  const voidBlock = voidProblem(booked.length, donations.length);
  const ended = status === "completed";
  const started = new Date(event.startTime) <= new Date();
  const showOnSite = !isCancelled && (started || summary.arrived > 0);
  // Attendance means nothing until donors can arrive.
  const bookingCols = showOnSite ? 4 : 3;
  const nameOf = (userId: string) => donorsById.get(userId)?.fullName || "Unknown donor";
  const fill = event.maxCapacity ? Math.min(100, Math.round((event.currentBookings / event.maxCapacity) * 100)) : null;
  const mapsUrl = `https://www.google.com/maps/search/?api=1&query=${event.location.lat},${event.location.lng}`;

  async function confirmCancel() {
    if (!event) return;
    setConfirmingCancel(false);
    try {
      const { notified } = await cancelEvent(event);
      if (notified) router.push("/events");
      else setActionError("The event was cancelled, but booked donors could not be notified. Please contact them directly.");
    } catch (err) {
      setActionError(friendlyError(err, "Could not cancel the event."));
    }
  }

  async function confirmCancelDeferral() {
    const deferral = cancellingDeferral;
    setCancellingDeferral(null);
    if (!deferral) return;
    setActionError(null);
    try {
      await cancelDeferral(deferral, me.id);
    } catch (err) {
      setActionError(friendlyError(err, "Could not cancel the deferral."));
    }
  }

  return (
    <PageBody>
      <PageHeader
        back={{ href: "/events", label: "Events" }}
        title={
          <span className="flex flex-wrap items-center gap-x-3 gap-y-1">
            {event.name}
            <StatusBadge tone={STATUS[status].tone}>{STATUS[status].label}</StatusBadge>
          </span>
        }
        description={[number, event.organizer].filter(Boolean).join(" · ")}
        // A finished event is a record of what happened: it can no longer be changed or cancelled.
        actions={
          <>
            <Button asChild variant="outline">
              <Link href={`/donations?src=e:${event.id}`}>View donation records</Link>
            </Button>
            {!isVoided && (
              <Button
                variant="ghost"
                className="text-muted-foreground"
                disabled={voidBlock !== null}
                title={voidBlock ?? "For an event made by mistake (a duplicate, a test, the wrong date). Nobody is told."}
                onClick={() => { setActionError(null); setVoiding("void"); }}
              >
                Void
              </Button>
            )}
            {isVoided && me.role === "super_admin" && (
              <Button variant="outline" onClick={() => { setActionError(null); setVoiding("unvoid"); }}>Bring back</Button>
            )}
            {!isCancelled && !isVoided && !ended && (
              <>
                <Button variant="outline" className="text-crimson" onClick={() => setConfirmingCancel(true)}>Cancel event</Button>
                <Button asChild>
                  <Link href={`/events/edit?id=${event.id}`}>Edit</Link>
                </Button>
              </>
            )}
          </>
        }
      />

      {isVoided && (
        <p className="rounded-lg border bg-card px-4 py-3 text-sm text-muted-foreground" role="status">
          <span className="font-medium text-foreground">Voided{event.voidedAt ? ` on ${formatDate(event.voidedAt)}` : ""}</span>
          {event.voidReason ? `: ${event.voidReason}.` : "."} It was made by mistake, so donors do not see it and it is left out of lists and reports.
          {number ? ` Its number ${number} is kept and not reused.` : ""}
        </p>
      )}
      {isCancelled && (
        <p className="rounded-lg border bg-card px-4 py-3 text-sm text-muted-foreground" role="status">
          This event was cancelled. Donors who had booked were notified, and it no longer appears in the donor app.
        </p>
      )}
      {notice === "not-notified" && (
        <p className="rounded-lg border border-wait/30 bg-card px-4 py-3 text-sm text-wait" role="status">
          The event was saved, but donors could not be notified (check your connection). The event itself is up to date.
        </p>
      )}
      {actionError && <p className="text-sm text-destructive" role="alert">{actionError}</p>}

      <div className="grid grid-cols-[minmax(0,1fr)] items-start gap-6 lg:grid-cols-[minmax(0,1fr)_340px] xl:grid-cols-[minmax(0,1fr)_380px]">
        <div className="space-y-6">
          {showOnSite && (
            <Section
              title={ended ? "How the event went" : "On site"}
              aside="Check-ins and deferrals are recorded on site in the admin app."
            >
              <div className="grid grid-cols-2 border-b sm:grid-cols-4 sm:divide-x">
                <Figure label="Booked" value={summary.booked} dot="bg-muted-foreground" />
                <Figure label="Arrived" value={summary.arrived} dot="bg-info" />
                <Figure label="Donated" value={summary.donated} dot="bg-ok" />
                <Figure label="Deferred" value={summary.deferred} dot="bg-wait" />
              </div>
              {summary.notArrived > 0 && (
                <p className={cn("border-b px-5 py-2.5 text-xs", ended ? "text-wait" : "text-muted-foreground")}>
                  {summary.notArrived} booked donor{summary.notArrived === 1 ? "" : "s"} {ended ? "did not come" : "not here yet"}
                </p>
              )}
              <div className="grid md:grid-cols-2 md:divide-x">
                <div className="px-5 py-4">
                  <h3 className="mb-2 text-xs font-medium text-muted-foreground">Waiting ({summary.waitingUserIds.length})</h3>
                  {summary.waitingUserIds.length === 0 && <p className="text-sm text-muted-foreground">No one checked in is waiting.</p>}
                  <ul className="divide-y text-sm">
                    {summary.waitingUserIds.map((uid) => {
                      const at = checkIns.data.find((c) => c.userId === uid)?.checkedInAt;
                      return (
                        <li key={uid} className="flex justify-between gap-3 py-2">
                          <span className="font-medium">{nameOf(uid)}</span>
                          <span className="text-muted-foreground">{at ? `checked in ${formatTime(at)}` : ""}</span>
                        </li>
                      );
                    })}
                  </ul>
                </div>
                <div className="border-t px-5 py-4 md:border-t-0">
                  <h3 className="mb-2 text-xs font-medium text-muted-foreground">Deferred ({deferrals.length})</h3>
                  {deferrals.length === 0 && <p className="text-sm text-muted-foreground">No one was deferred.</p>}
                  <ul className="divide-y text-sm">
                    {deferrals.map((d) => (
                      <li key={d.id} className="flex justify-between gap-3 py-2">
                        <span className="font-medium">{nameOf(d.userId)}</span>
                        <span className="text-right text-muted-foreground">
                          {d.reason} · {d.deferredUntil ? `until ${formatDate(d.deferredUntil)}` : "permanent"}
                          {canCancelDeferral(d, me) && (
                            <button className="ml-2 text-xs text-destructive underline underline-offset-2" onClick={() => setCancellingDeferral(d)}>
                              Cancel
                            </button>
                          )}
                        </span>
                      </li>
                    ))}
                  </ul>
                  {deferrals.some((d) => !canCancelDeferral(d, me)) && (
                    <p className="mt-2 text-xs text-muted-foreground">Only whoever recorded a deferral, or a super admin, can cancel it.</p>
                  )}
                </div>
              </div>
            </Section>
          )}

          <Section
            title="Bookings"
            meta={booked.length}
            aside={cancelledBookings > 0 && `${cancelledBookings} cancelled booking${cancelledBookings === 1 ? "" : "s"} not shown`}
          >
            <div className="overflow-x-auto">
              <table className={table.table}>
                <thead>
                  <tr className={table.headRow}>
                    <th className={cn(table.th, "pl-5")}>Donor</th>
                    <th className={table.th}>Blood No.</th>
                    <th className={cn(table.th, !showOnSite && "pr-5")}>Booked on</th>
                    {showOnSite && <th className={cn(table.th, "pr-5")}>Attendance</th>}
                  </tr>
                </thead>
                <tbody>
                  {bookings.loading && <tr><td colSpan={bookingCols} className={table.empty}>Loading…</td></tr>}
                  {!bookings.loading && booked.length === 0 && (
                    <tr><td colSpan={bookingCols} className={table.empty}>No one has booked yet. Donors book this event from the donor app.</td></tr>
                  )}
                  {booked.map((b) => (
                    <tr key={b.id} className={table.row}>
                      <td className={cn(table.td, "pl-5 font-medium")}>{b.donor?.fullName || "Unknown donor"}</td>
                      <td className={cn(table.td, "text-muted-foreground tabular-nums")}>{b.donor?.bloodNo || "—"}</td>
                      <td className={cn(table.td, "whitespace-nowrap text-muted-foreground", !showOnSite && "pr-5")}>{b.bookedAt ? formatDateTime(b.bookedAt) : "—"}</td>
                      {showOnSite && <td className={cn(table.td, "pr-5")}><StateBadge state={summary.stateOf(b.userId)} ended={ended} /></td>}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </Section>

          <Section title="Donations recorded" meta={`${donations.length} · ${donatedMl} ml`}>
            <div className="overflow-x-auto">
              <table className={table.table}>
                <thead>
                  <tr className={table.headRow}>
                    <th className={cn(table.th, "pl-5")}>Donor</th>
                    <th className={table.th}>Blood type</th>
                    <th className={table.th}>Volume</th>
                    <th className={cn(table.th, "pr-5")}>Recorded</th>
                  </tr>
                </thead>
                <tbody>
                  {records.loading && <tr><td colSpan={4} className={table.empty}>Loading…</td></tr>}
                  {!records.loading && donations.length === 0 && (
                    <tr><td colSpan={4} className={table.empty}>No donations recorded yet. Staff record them on site in the admin app.</td></tr>
                  )}
                  {donations.map((d) => (
                    <tr key={d.id} className={table.row}>
                      <td className={cn(table.td, "pl-5 font-medium")}>{d.donorName}</td>
                      <td className={table.td}>
                        <span className="rounded-full bg-crimson-soft px-2 py-0.5 text-xs font-semibold text-crimson">{d.bloodType}</span>
                      </td>
                      <td className={cn(table.td, "tabular-nums")}>{d.volumeMl} ml</td>
                      <td className={cn(table.td, "pr-5 whitespace-nowrap text-muted-foreground")}>{formatDateTime(d.donationDate)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </Section>

          <NoticesSentCard
            className={cn(card, "px-5 py-4")}
            relatedId={event.id}
            about={{ targetType: "event", targetLabel: event.name }}
            canWithdraw={me.role === "super_admin" || event.ownerId === me.id}
          />
        </div>

        <aside className={cn(card, "divide-y overflow-hidden lg:sticky lg:top-20")}>
          <EventMap
            center={event.location}
            marker={event.location}
            className="h-48 rounded-none border-0"
          />
          <Fact label="When">
            <p className="font-medium">{formatWeekdayDate(event.startTime)}</p>
            <p className="text-muted-foreground">{formatTime(event.startTime)} – {formatTime(event.endTime)}</p>
          </Fact>
          <Fact label="Venue">
            <p className="font-medium">{event.locationName}</p>
            <p className="text-muted-foreground">{event.address}</p>
            <a
              href={mapsUrl}
              target="_blank"
              rel="noreferrer"
              className="mt-1.5 inline-flex items-center gap-1 text-xs font-medium underline underline-offset-4 decoration-foreground/30 hover:decoration-foreground"
            >
              Open in Google Maps
              <ExternalLink className="h-3 w-3" aria-hidden />
            </a>
          </Fact>
          <Fact label="Capacity">
            <p>
              <span className="font-medium tabular-nums">{event.currentBookings}</span>
              <span className="text-muted-foreground">{event.maxCapacity ? ` of ${event.maxCapacity} places booked` : " booked, no limit"}</span>
            </p>
            {fill !== null && (
              <div className="mt-2 h-1 overflow-hidden rounded-sm bg-secondary" aria-hidden>
                <div className="h-full rounded-sm bg-foreground" style={{ width: `${fill}%` }} />
              </div>
            )}
          </Fact>
          <Fact label="Owner">
            <OwnerField item={{ kind: "event", id: event.id, label: event.name, ownerId: event.ownerId }} />
          </Fact>
          {event.description && (
            <Fact label="Description">
              <p className="whitespace-pre-line text-muted-foreground">{event.description}</p>
            </Fact>
          )}
        </aside>
      </div>

      {voiding === "void" && (
        <ReasonDialog
          title="Void this event?"
          description={<>For an event made by mistake. Nobody has booked, so nobody is told. Donors stop seeing it, it leaves the lists and reports, and {number ?? "its number"} is not reused. A super admin can bring it back.</>}
          confirmLabel="Void event"
          reasonPlaceholder="e.g. Duplicate of EVT-2026-0012"
          destructive
          onConfirm={async (reason) => {
            try {
              await voidEvent(event, reason, me.id);
              setVoiding(null);
            } catch (err) {
              throw new Error(friendlyError(err, "Could not void the event."));
            }
          }}
          onCancel={() => setVoiding(null)}
        />
      )}
      {voiding === "unvoid" && (
        <ReasonDialog
          title="Bring this event back?"
          description="It becomes a normal event again: donors can see and book it, and it counts in lists and reports."
          confirmLabel="Bring back"
          reasonOptional
          onConfirm={async (reason) => {
            try {
              await unvoidEvent(event, reason);
              setVoiding(null);
            } catch (err) {
              throw new Error(friendlyError(err, "Could not bring the event back."));
            }
          }}
          onCancel={() => setVoiding(null)}
        />
      )}
      <ConfirmDialog
        open={confirmingCancel}
        title="Cancel event?"
        description={`Cancel "${event.name}"? Booked users will be notified. This cannot be undone.`}
        confirmLabel="Cancel Event"
        cancelLabel="Keep"
        destructive
        onConfirm={confirmCancel}
        onCancel={() => setConfirmingCancel(false)}
      />
      <ConfirmDialog
        open={cancellingDeferral !== null}
        title="Cancel this deferral?"
        description={`Only if it was entered by mistake. ${cancellingDeferral ? nameOf(cancellingDeferral.userId) : "The donor"} can then book and donate again, unless a recent donation or another deferral still applies.`}
        confirmLabel="Cancel deferral"
        cancelLabel="Keep"
        destructive
        onConfirm={confirmCancelDeferral}
        onCancel={() => setCancellingDeferral(null)}
      />
    </PageBody>
  );
}

/** Reads the id from ?id= (see the route's page.tsx for why). */
export function EventDetailClientFromUrl() {
  const params = useSearchParams();
  return <EventDetailClient id={params.get("id")} notice={params.get("notice")} />;
}
