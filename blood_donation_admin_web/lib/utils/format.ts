/**
 * The console's one way of writing dates and times, the same as the admin
 * app's (lib/config/formats.dart): "1 Nov 2026", "1 Nov 2026, 9:05 am". Always
 * in Malaysia time, whatever time zone the admin's computer is set to.
 */
const TIME_ZONE = "Asia/Kuala_Lumpur";

const date = new Intl.DateTimeFormat("en-GB", { day: "numeric", month: "short", year: "numeric", timeZone: TIME_ZONE });
const weekdayDate = new Intl.DateTimeFormat("en-GB", { weekday: "short", day: "numeric", month: "short", year: "numeric", timeZone: TIME_ZONE });
const dateTime = new Intl.DateTimeFormat("en-GB", {
  day: "numeric", month: "short", year: "numeric", hour: "numeric", minute: "2-digit", hour12: true, timeZone: TIME_ZONE,
});
const time = new Intl.DateTimeFormat("en-GB", { hour: "numeric", minute: "2-digit", hour12: true, timeZone: TIME_ZONE });
const monthShort = new Intl.DateTimeFormat("en-GB", { month: "short", timeZone: TIME_ZONE });
const dayOfMonth = new Intl.DateTimeFormat("en-GB", { day: "numeric", timeZone: TIME_ZONE });

const asDate = (value: string | Date) => (value instanceof Date ? value : new Date(value));

/** "1 Nov 2026" */
export const formatDate = (value: string | Date) => date.format(asDate(value));
/** "Sun, 1 Nov 2026" */
export const formatWeekdayDate = (value: string | Date) => weekdayDate.format(asDate(value));
/** "1 Nov 2026, 9:05 am" */
export const formatDateTime = (value: string | Date) => dateTime.format(asDate(value));
/** "9:05 am" */
export const formatTime = (value: string | Date) => time.format(asDate(value));
/** "Nov" and "1", for a calendar-style date badge. */
export const formatMonthShort = (value: string | Date) => monthShort.format(asDate(value));
export const formatDayOfMonth = (value: string | Date) => dayOfMonth.format(asDate(value));

/** "Just now", "5 hours ago", "3 days ago", "4 months ago": how long since a moment. */
export function timeAgo(value: string | Date, now: Date = new Date()): string {
  const minutes = Math.floor((now.getTime() - asDate(value).getTime()) / 60000);
  if (minutes < 1) return "Just now";
  if (minutes < 60) return `${minutes} minute${minutes === 1 ? "" : "s"} ago`;
  const hours = Math.floor(minutes / 60);
  if (hours < 24) return `${hours} hour${hours === 1 ? "" : "s"} ago`;
  const days = Math.floor(hours / 24);
  if (days < 31) return `${days} day${days === 1 ? "" : "s"} ago`;
  const months = Math.floor(days / 30.44);
  if (months < 12) return `${months} month${months === 1 ? "" : "s"} ago`;
  const years = Math.floor(days / 365.25);
  return `${years} year${years === 1 ? "" : "s"} ago`;
}
