"use client";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { describeSchedule, toDateInput, type EventSchedule } from "@/lib/data/event-schedule";

/** An hour after `time` ("HH:MM"), kept within the same day. */
function anHourAfter(time: string): string {
  const [h, m] = time.split(":").map(Number);
  return h >= 23 ? "23:59" : `${String(h + 1).padStart(2, "0")}:${String(m).padStart(2, "0")}`;
}

/**
 * The date, start time and end time of an event; the event is one day long.
 * `minDate` is the earliest day the picker offers (today unless given).
 */
export function EventScheduleFields({ value, onChange, minDate }: {
  value: EventSchedule;
  onChange: (s: EventSchedule) => void;
  minDate?: string;
}) {
  const summary = describeSchedule(value);

  function changeStart(start: string) {
    // Moving the start past the end would leave an impossible range, so the end follows.
    const end = start && value.end <= start ? anHourAfter(start) : value.end;
    onChange({ ...value, start, end });
  }

  return (
    <div className="space-y-2">
      <div className="grid gap-4 sm:grid-cols-3">
        <div className="space-y-2">
          <Label htmlFor="date">Date</Label>
          <Input
            id="date"
            type="date"
            min={minDate ?? toDateInput(new Date())}
            value={value.date}
            onChange={(e) => onChange({ ...value, date: e.target.value })}
            required
          />
        </div>
        <div className="space-y-2">
          <Label htmlFor="startTime">Start time</Label>
          <Input
            id="startTime"
            type="time"
            value={value.start}
            onChange={(e) => changeStart(e.target.value)}
            required
          />
        </div>
        <div className="space-y-2">
          <Label htmlFor="endTime">End time</Label>
          <Input
            id="endTime"
            type="time"
            min={value.start || undefined}
            value={value.end}
            onChange={(e) => onChange({ ...value, end: e.target.value })}
            required
          />
        </div>
      </div>
      {summary && <p className="text-xs text-muted-foreground">{summary}</p>}
    </div>
  );
}
