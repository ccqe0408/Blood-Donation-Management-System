"use client";
import { useState } from "react";
import { Input } from "@/components/ui/input";
import { titleCaseLowercaseWords } from "@/lib/utils/text";

type TitleCaseInputProps = Omit<React.ComponentProps<"input">, "value" | "onChange"> & {
  value: string;
  onValueChange: (value: string) => void;
};

/**
 * A name or address field that capitalises all-lowercase words when the admin
 * leaves it ("hospital tasek" → "Hospital Tasek"), with an Undo. Once the admin
 * undoes it or edits the result, the field is left as they type it for the rest
 * of the form.
 */
export function TitleCaseInput({ value, onValueChange, onBlur, ...props }: TitleCaseInputProps) {
  const [typed, setTyped] = useState<string | null>(null);
  const [leaveAlone, setLeaveAlone] = useState(false);

  return (
    <div className="space-y-1">
      <Input
        {...props}
        value={value}
        onChange={(e) => {
          if (typed !== null) {
            setTyped(null);
            setLeaveAlone(true);
          }
          onValueChange(e.target.value);
        }}
        onBlur={(e) => {
          onBlur?.(e);
          if (leaveAlone) return;
          const fixed = titleCaseLowercaseWords(value);
          if (fixed !== value) {
            setTyped(value);
            onValueChange(fixed);
          }
        }}
      />
      {typed !== null && (
        <p className="text-xs text-muted-foreground">
          Capitalised automatically ·{" "}
          <button
            type="button"
            className="font-medium text-foreground underline underline-offset-2"
            onClick={() => {
              onValueChange(typed);
              setTyped(null);
              setLeaveAlone(true);
            }}
          >
            Undo
          </button>
        </p>
      )}
    </div>
  );
}
