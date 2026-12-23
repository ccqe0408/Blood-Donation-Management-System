"use client";
import { useRef } from "react";
import { Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { FieldError, invalidClass, type FieldErrors } from "@/components/ui/form-errors";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  APPEAL_TYPE_LABELS, URGENCY_HINTS, URGENCY_LABELS, type AppealType, type AppealUrgency, type BankContact,
} from "@/lib/data/appeals";
import { cn } from "@/lib/utils/cn";

const APPEAL_TYPE_HINTS: Record<AppealType, string> = {
  emergency: "A particular patient needs this blood, e.g. after an accident or for an operation.",
  low_inventory: "The blood bank's stock is low; top it up so it is ready when needed.",
};

/** Lines added to the notes with one click; the admin fills in the brackets. Phone and hours have their own fields. */
const NOTE_TEMPLATES = [
  { label: "Parking / directions", text: "Parking / directions: [ ]" },
];

const CONTACT_FIELDS: { key: keyof BankContact; label: string; placeholder: string; max: number }[] = [
  { key: "bankPhone", label: "Blood bank phone (optional)", placeholder: "03-2613 2688", max: 30 },
  { key: "hoursEn", label: "Donation hours, English (optional)", placeholder: "Mon to Fri, 8 am to 5 pm", max: 200 },
  { key: "hoursMs", label: "Donation hours, Malay (optional)", placeholder: "Isnin hingga Jumaat, 8 pagi hingga 5 petang", max: 200 },
];

/** How donors reach the blood bank and when it takes donations. */
export function BankContactFields({ value, onChange, errors, disabled, hint }: {
  value: BankContact;
  onChange: (change: Partial<BankContact>) => void;
  errors: FieldErrors;
  disabled?: boolean;
  /** Shown under the fields, e.g. to check them after the blood bank changed. */
  hint?: string | null;
}) {
  return (
    <div className="space-y-4">
      {CONTACT_FIELDS.map((f) => (
        <div key={f.key} className="space-y-2">
          <Label htmlFor={f.key}>{f.label}</Label>
          <Input
            id={f.key}
            type={f.key === "bankPhone" ? "tel" : "text"}
            value={value[f.key]}
            maxLength={f.max}
            placeholder={f.placeholder}
            disabled={disabled}
            aria-invalid={!!errors[f.key]}
            className={invalidClass(errors[f.key])}
            onChange={(e) => onChange({ [f.key]: e.target.value })}
          />
          <FieldError message={errors[f.key]} />
        </div>
      ))}
      {hint && <p className="text-xs font-medium" role="status">{hint}</p>}
      <p className="text-xs text-muted-foreground">
        Shown to donors with the appeal. Without Malay hours they see the English ones; with neither phone nor hours they are asked to contact the blood bank before going.
      </p>
    </div>
  );
}

export function AppealTypePicker({ value, onChange, disabled }: { value: AppealType; onChange: (t: AppealType) => void; disabled?: boolean }) {
  return (
    <div className="space-y-2">
      <Label>Appeal type</Label>
      <div className="flex flex-wrap gap-2" role="radiogroup" aria-label="Appeal type">
        {(Object.keys(APPEAL_TYPE_LABELS) as AppealType[]).map((k) => (
          <button
            key={k}
            type="button"
            role="radio"
            aria-checked={value === k}
            disabled={disabled}
            onClick={() => onChange(k)}
            className={cn(
              "rounded-md border px-3 py-1.5 text-sm disabled:opacity-50",
              value === k ? "bg-destructive text-destructive-foreground border-destructive" : "border-input",
            )}
          >
            {APPEAL_TYPE_LABELS[k]}
          </button>
        ))}
      </div>
      <p className="text-xs text-muted-foreground">{APPEAL_TYPE_HINTS[value]}</p>
    </div>
  );
}

export function UrgencyPicker({ value, onChange, disabled }: { value: AppealUrgency; onChange: (u: AppealUrgency) => void; disabled?: boolean }) {
  return (
    <div className="space-y-2">
      <Label>Urgency</Label>
      <div className="grid gap-2" role="radiogroup" aria-label="Urgency">
        {(Object.keys(URGENCY_LABELS) as AppealUrgency[]).map((u) => (
          <button
            key={u}
            type="button"
            role="radio"
            aria-checked={value === u}
            disabled={disabled}
            onClick={() => onChange(u)}
            className={cn(
              "flex items-baseline gap-3 rounded-md border px-3 py-2 text-left text-sm disabled:opacity-50",
              value === u ? "border-destructive bg-destructive/5" : "border-input",
            )}
          >
            <span className={cn("w-16 shrink-0 font-semibold", value === u && "text-destructive")}>{URGENCY_LABELS[u]}</span>
            <span className="text-xs text-muted-foreground">{URGENCY_HINTS[u]}</span>
          </button>
        ))}
      </div>
    </div>
  );
}

/** Notes for donors, with buttons that add a template line and select its first blank. */
export function NotesField({ value, onChange, disabled }: { value: string; onChange: (v: string) => void; disabled?: boolean }) {
  const ref = useRef<HTMLTextAreaElement>(null);

  function insert(text: string) {
    const before = value.trimEnd();
    const start = before ? before.length + 1 : 0;
    onChange(before ? `${before}\n${text}` : text);
    requestAnimationFrame(() => {
      const area = ref.current;
      if (!area) return;
      const blank = start + text.indexOf("[ ]");
      area.focus();
      area.setSelectionRange(blank, blank + 3);
    });
  }

  return (
    <div className="space-y-2">
      <Label htmlFor="description">Notes for donors (optional)</Label>
      <div className="flex flex-wrap gap-1.5" aria-label="Insert a line into the notes">
        {NOTE_TEMPLATES.map((t) => (
          <Button key={t.label} type="button" variant="outline" size="sm" className="h-7 text-xs" disabled={disabled} onClick={() => insert(t.text)}>
            <Plus />{t.label}
          </Button>
        ))}
      </div>
      <textarea
        ref={ref}
        id="description"
        disabled={disabled}
        className="flex w-full rounded-md border border-input bg-transparent px-3 py-2 text-sm shadow-sm disabled:opacity-50"
        rows={4}
        placeholder="e.g. Bring your IC."
        value={value}
        onChange={(e) => onChange(e.target.value)}
      />
    </div>
  );
}
