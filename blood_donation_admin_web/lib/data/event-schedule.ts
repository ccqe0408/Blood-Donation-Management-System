import { formatTime, formatWeekdayDate } from "@/lib/utils/format";
/**
 * An event's schedule as the create and edit forms hold it: one day, with a
 * start and an end time on that day. Always Malaysia time, whatever time zone
 * the admin's computer is set to - donors read the same times in the app.
 */
export type EventSchedule = { date: string; start: string; end: string };

const ZONE = "Asia/Kuala_Lumpur";
const OFFSET = "+08:00";

/** The Malaysia calendar day of an instant, as the value of an <input type="date">. */
export function toDateInput(d: Date): string {
  return d.toLocaleDateString("en-CA", { timeZone: ZONE }); // en-CA writes YYYY-MM-DD
}

function toTimeInput(d: Date): string {
  return d.toLocaleTimeString("en-GB", { timeZone: ZONE, hour: "2-digit", minute: "2-digit", hour12: false });
}

/** The day after a "YYYY-MM-DD" date. */
function nextDay(date: string): string {
  const [y, m, d] = date.split("-").map(Number);
  return new Date(Date.UTC(y, m - 1, d + 1)).toISOString().slice(0, 10);
}

/** A new event's schedule: tomorrow, 09:00 to 17:00. */
export function defaultSchedule(now: Date = new Date()): EventSchedule {
  return { date: nextDay(toDateInput(now)), start: "09:00", end: "17:00" };
}

/** A stored event's schedule, for the edit form. */
export function scheduleFromIso(startIso: string, endIso: string): EventSchedule {
  const start = new Date(startIso);
  return { date: toDateInput(start), start: toTimeInput(start), end: toTimeInput(new Date(endIso)) };
}

/** The schedule as start and end instants (ISO strings). */
export function scheduleToIso(s: EventSchedule): { startTime: string; endTime: string } {
  const at = (time: string) => new Date(`${s.date}T${time}:00${OFFSET}`).toISOString();
  return { startTime: at(s.start), endTime: at(s.end) };
}

/** The start and end of the Malaysia calendar day an instant falls on. */
export function malaysiaDayBounds(iso: string): { dayStart: Date; dayEnd: Date } {
  const date = toDateInput(new Date(iso));
  return { dayStart: new Date(`${date}T00:00:00${OFFSET}`), dayEnd: new Date(`${nextDay(date)}T00:00:00${OFFSET}`) };
}

/**
 * Why the schedule cannot be saved, or null when it can. An event may not start
 * in the past, except when editing one whose start time is left as it was.
 */
export function scheduleError(s: EventSchedule, now: Date = new Date(), unchangedStartIso?: string): string | null {
  if (!s.date || !s.start || !s.end) return "Please choose the event's date, start time and end time.";
  if (s.end <= s.start) return "End time must be later than start time on the same day.";
  const { startTime } = scheduleToIso(s);
  const startUnchanged = unchangedStartIso !== undefined && new Date(unchangedStartIso).getTime() === new Date(startTime).getTime();
  if (!startUnchanged && new Date(startTime) <= now) return "The event must start in the future.";
  return null;
}

/** e.g. "Sat, 7 Nov 2026 · 9:00 am – 5:00 pm (8 h, Malaysia time)", so the chosen day reads the same whatever the browser's date format. */
export function describeSchedule(s: EventSchedule): string | null {
  if (!s.date || !s.start || !s.end || s.end <= s.start) return null;
  const { startTime, endTime } = scheduleToIso(s);
  const day = formatWeekdayDate(startTime);
  const minutes = (new Date(endTime).getTime() - new Date(startTime).getTime()) / 60000;
  const length = minutes % 60 === 0 ? `${minutes / 60} h` : `${Math.floor(minutes / 60)} h ${minutes % 60} min`;
  return `${day} · ${formatTime(startTime)} – ${formatTime(endTime)} (${length}, Malaysia time)`;
}
