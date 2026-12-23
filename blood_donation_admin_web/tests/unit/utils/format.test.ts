import { describe, it, expect } from "vitest";
import { formatDate, formatDateTime, formatDayOfMonth, formatMonthShort, formatTime, formatWeekdayDate } from "@/lib/utils/format";

describe("format", () => {
  // 1 Nov 2026, 9:05 am in Malaysia (UTC+8); still 31 Oct in UTC.
  const at = "2026-11-01T01:05:00.000Z";

  it("writes dates and times as the admin app does, in Malaysia time", () => {
    expect(formatDate(at)).toBe("1 Nov 2026");
    expect(formatWeekdayDate(at)).toBe("Sun, 1 Nov 2026");
    expect(formatDateTime(at)).toBe("1 Nov 2026, 9:05 am");
    expect(formatTime(at)).toBe("9:05 am");
    expect([formatDayOfMonth(at), formatMonthShort(at)]).toEqual(["1", "Nov"]);
  });

  it("uses the Malaysian day even when it is still the day before in UTC", () => {
    expect(formatDate("2026-10-31T17:00:00.000Z")).toBe("1 Nov 2026");
  });
});
