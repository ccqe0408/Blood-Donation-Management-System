/** How a figure moved against an earlier one, for the small line under a dashboard card. */
export interface Trend {
  text: string;
  direction: "up" | "down" | "flat";
}

/** The same stretch of last month: from its 1st to the same day and time (shortened in a shorter month). */
export function samePeriodLastMonth(now: Date = new Date()): { start: Date; end: Date } {
  const start = new Date(now.getFullYear(), now.getMonth() - 1, 1);
  const lastDay = new Date(now.getFullYear(), now.getMonth(), 0).getDate();
  const end = new Date(
    now.getFullYear(), now.getMonth() - 1, Math.min(now.getDate(), lastDay),
    now.getHours(), now.getMinutes(), now.getSeconds(), now.getMilliseconds(),
  );
  return { start, end };
}

/** e.g. "+3 vs yesterday". */
export function countTrend(current: number, previous: number, against: string): Trend {
  const diff = current - previous;
  if (diff === 0) return { text: `Same as ${against}`, direction: "flat" };
  return { text: `${diff > 0 ? "+" : "−"}${Math.abs(diff)} vs ${against}`, direction: diff > 0 ? "up" : "down" };
}

/** e.g. "+12% vs this time last month"; with nothing to compare against, says so. */
export function percentTrend(current: number, previous: number, against: string): Trend {
  if (previous === 0) {
    return current === 0
      ? { text: `Same as ${against}`, direction: "flat" }
      : { text: `None ${against}`, direction: "up" };
  }
  const pct = Math.round(((current - previous) / previous) * 100);
  if (pct === 0) return { text: `Same as ${against}`, direction: "flat" };
  return { text: `${pct > 0 ? "+" : "−"}${Math.abs(pct)}% vs ${against}`, direction: pct > 0 ? "up" : "down" };
}
