// Donations per day for the dashboard's trend chart: the last N days ending
// today, oldest first, with days that had no donations kept at 0 so the bars
// line up with the calendar.

export const TREND_DAYS = 14;

export interface DayCount {
  day: Date;
  count: number;
}

/** The first day shown: today and the days before it. */
export function trendStart(now: Date = new Date(), days: number = TREND_DAYS): Date {
  return new Date(now.getFullYear(), now.getMonth(), now.getDate() - (days - 1));
}

function dayKey(d: Date): string {
  return `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`;
}

/** Counts donation dates per calendar day; dates outside the window are ignored. */
export function dailyCounts(dates: Date[], now: Date = new Date(), days: number = TREND_DAYS): DayCount[] {
  const start = trendStart(now, days);
  const result: DayCount[] = [];
  const index = new Map<string, number>();
  for (let i = 0; i < days; i++) {
    const day = new Date(start.getFullYear(), start.getMonth(), start.getDate() + i);
    index.set(dayKey(day), i);
    result.push({ day, count: 0 });
  }
  for (const d of dates) {
    const i = index.get(dayKey(d));
    if (i !== undefined) result[i].count++;
  }
  return result;
}

const STEPS = [1, 2, 5, 10, 20, 25, 50, 100, 200, 250, 500, 1000];

/**
 * The chart scale: a gridline step from a short list of round numbers, so that
 * at most four steps cover the highest day, and a top that is a whole number
 * of steps. Every gridline label is then a whole, evenly spaced number.
 */
export function chartScale(value: number): { max: number; step: number } {
  if (value <= 0) return { max: 4, step: 1 };
  const step = STEPS.find((s) => s * 4 >= value) ?? STEPS[STEPS.length - 1];
  return { max: step * Math.ceil(value / step), step };
}

/** The chart's summary line: donations in the period and the average per day, to one decimal. */
export function trendSummary(days: DayCount[]): { total: number; perDay: number } {
  const total = days.reduce((sum, d) => sum + d.count, 0);
  return { total, perDay: days.length ? Math.round((total / days.length) * 10) / 10 : 0 };
}
