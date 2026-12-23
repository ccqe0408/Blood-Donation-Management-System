export function startOfToday(now: Date = new Date()): Date {
  return new Date(now.getFullYear(), now.getMonth(), now.getDate());
}

export function startOfThisMonth(now: Date = new Date()): Date {
  return new Date(now.getFullYear(), now.getMonth(), 1);
}

/** Malaysia is UTC+8 all year (no daylight saving). */
const MALAYSIA_OFFSET_MS = 8 * 60 * 60 * 1000;

/**
 * The calendar day of a moment in Malaysia, as YYYY-MM-DD (as typed in a date
 * box). Not toISOString(), which gives the UTC day: a donation at 7 am in
 * Malaysia would fall on the day before. Fixed to Malaysian time so a report
 * reads the same whatever time zone the computer is set to.
 */
export function dateKey(moment: Date | string): string {
  const d = typeof moment === "string" ? new Date(moment) : moment;
  return new Date(d.getTime() + MALAYSIA_OFFSET_MS).toISOString().slice(0, 10);
}

export interface EventSpan {
  start: Date;
  end: Date;
  cancelled: boolean;
}

/**
 * Events not cancelled that run at some point today, and those that start after
 * today - the same split as the admin app's dashboard.
 */
export function eventDayCounts(events: EventSpan[], now: Date = new Date()): { today: number; upcoming: number } {
  const dayStart = startOfToday(now);
  const tomorrow = new Date(dayStart.getFullYear(), dayStart.getMonth(), dayStart.getDate() + 1);
  let today = 0;
  let upcoming = 0;
  for (const e of events) {
    if (e.cancelled) continue;
    if (e.start >= tomorrow) upcoming++;
    else if (e.end >= dayStart) today++;
  }
  return { today, upcoming };
}

/** A date range filter's choice: a preset, or "custom" with its own days. */
export type RangePreset =
  | "" | "today" | "yesterday" | "last7" | "next3" | "next7" | "week" | "month" | "lastmonth" | "quarter" | "year" | "lastyear" | "custom";

export const RANGE_LABELS: Record<RangePreset, string> = {
  "": "Any time",
  today: "Today",
  yesterday: "Yesterday",
  last7: "Last 7 days",
  next3: "Next 3 days",
  next7: "Next 7 days",
  week: "This week",
  month: "This month",
  lastmonth: "Last month",
  quarter: "This quarter",
  year: "This year",
  lastyear: "Last year",
  custom: "Custom range",
};

/** A range as kept in the address bar: ?range=month, or ?range=custom&from=…&to=… */
export interface DateRangeValue {
  range: string;
  from: string;
  to: string;
}

/** The preset in force; a link with only from/to (older dashboard links) counts as custom. */
export function rangePreset(v: DateRangeValue): RangePreset {
  if (v.range && v.range in RANGE_LABELS) return v.range as RangePreset;
  return v.from || v.to ? "custom" : "";
}

const addDays = (d: Date, n: number) => new Date(d.getFullYear(), d.getMonth(), d.getDate() + n);

/** The first and last day (YYYY-MM-DD, both included) of a range, or null for any time. */
export function rangeBounds(v: DateRangeValue, now: Date = new Date()): { from: string; to: string } | null {
  const today = startOfToday(now);
  const span = (a: Date, b: Date) => ({ from: dateKey(a), to: dateKey(b) });
  switch (rangePreset(v)) {
    case "": return null;
    case "today": return span(today, today);
    case "yesterday": return span(addDays(today, -1), addDays(today, -1));
    case "last7": return span(addDays(today, -6), today);
    case "next3": return span(today, addDays(today, 3));
    case "next7": return span(today, addDays(today, 7));
    case "week": {
      const monday = addDays(today, -((today.getDay() + 6) % 7));
      return span(monday, addDays(monday, 6));
    }
    case "month": return span(new Date(today.getFullYear(), today.getMonth(), 1), new Date(today.getFullYear(), today.getMonth() + 1, 0));
    case "lastmonth": return span(new Date(today.getFullYear(), today.getMonth() - 1, 1), new Date(today.getFullYear(), today.getMonth(), 0));
    case "quarter": {
      const first = today.getMonth() - (today.getMonth() % 3);
      return span(new Date(today.getFullYear(), first, 1), new Date(today.getFullYear(), first + 3, 0));
    }
    case "year": return span(new Date(today.getFullYear(), 0, 1), new Date(today.getFullYear(), 11, 31));
    case "lastyear": return span(new Date(today.getFullYear() - 1, 0, 1), new Date(today.getFullYear() - 1, 11, 31));
    case "custom": {
      if (!v.from && !v.to) return null;
      return { from: v.from || "0000-01-01", to: v.to || "9999-12-31" };
    }
  }
}

/** Whether a span of time (start to end, or one moment) touches the range. */
export function overlapsRange(start: string, end: string, bounds: { from: string; to: string } | null): boolean {
  if (!bounds) return true;
  return dateKey(start) <= bounds.to && dateKey(end) >= bounds.from;
}

const SHORT = new Intl.DateTimeFormat("en-MY", { day: "numeric", month: "short", year: "numeric" });
const short = (key: string) => SHORT.format(new Date(`${key}T00:00:00`));

/** What the filter button says: the preset, or the custom days. */
export function rangeLabel(v: DateRangeValue, anyLabel = RANGE_LABELS[""]): string {
  const preset = rangePreset(v);
  if (preset === "") return anyLabel;
  if (preset !== "custom") return RANGE_LABELS[preset];
  if (v.from && v.to) return v.from === v.to ? short(v.from) : `${short(v.from)} – ${short(v.to)}`;
  if (v.from) return `From ${short(v.from)}`;
  if (v.to) return `Until ${short(v.to)}`;
  return RANGE_LABELS.custom;
}

/** Whether a custom range was typed the wrong way round (start after end). */
export function rangeIsBackwards(v: DateRangeValue): boolean {
  return rangePreset(v) === "custom" && !!v.from && !!v.to && v.from > v.to;
}

const keyToDate = (key: string) => {
  const [y, m, d] = key.split("-").map(Number);
  return new Date(y, m - 1, d);
};

/** The day [months] calendar months away, kept inside a shorter month (31 Mar - 1 month = 28 or 29 Feb). */
function shiftMonths(key: string, months: number): string {
  const d = keyToDate(key);
  const lastDay = new Date(d.getFullYear(), d.getMonth() + months + 1, 0).getDate();
  return dateKey(new Date(d.getFullYear(), d.getMonth() + months, Math.min(d.getDate(), lastDay)));
}

/**
 * The stretch a report is compared with: the same length of time just before.
 * A range running past today is cut at today first, so "this month" so far is
 * set against the same days of last month, not a whole month. Calendar ranges
 * step back by calendar months (a quarter by three, a year by twelve); a custom
 * range steps back by its own number of days. Null for "any time".
 */
export function previousPeriod(
  v: DateRangeValue,
  now: Date = new Date(),
): { from: string; to: string; against: string } | null {
  const bounds = rangeBounds(v, now);
  if (!bounds || rangeIsBackwards(v) || bounds.from === "0000-01-01") return null;
  const today = dateKey(now);
  const to = bounds.to > today ? today : bounds.to;
  if (to < bounds.from) return null;
  const preset = rangePreset(v);
  const calendar: Partial<Record<RangePreset, [number, string]>> = {
    month: [1, "same days last month"],
    lastmonth: [1, "the month before"],
    quarter: [3, "same days last quarter"],
    year: [12, "same days last year"],
    lastyear: [12, "the year before"],
  };
  const step = calendar[preset];
  if (step) {
    const [months, against] = step;
    const whole = preset === "lastmonth" || preset === "lastyear";
    const end = whole ? dateKey(new Date(keyToDate(bounds.from).getTime() - 86_400_000)) : shiftMonths(to, -months);
    return { from: shiftMonths(bounds.from, -months), to: end, against };
  }
  const start = keyToDate(bounds.from);
  const days = Math.round((keyToDate(to).getTime() - start.getTime()) / 86_400_000) + 1;
  const before = (n: number) => dateKey(new Date(start.getFullYear(), start.getMonth(), start.getDate() - n));
  return { from: before(days), to: before(1), against: `previous ${days} day${days === 1 ? "" : "s"}` };
}

/** The query string that opens another page on the same days: range=custom&from=…&to=… */
export function rangeQuery(bounds: { from: string; to: string } | null): string {
  if (!bounds) return "";
  const from = bounds.from === "0000-01-01" ? "" : bounds.from;
  const to = bounds.to === "9999-12-31" ? "" : bounds.to;
  return new URLSearchParams({ range: "custom", from, to }).toString();
}
