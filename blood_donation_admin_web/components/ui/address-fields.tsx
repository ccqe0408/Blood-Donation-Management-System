"use client";
import { Label } from "@/components/ui/label";
import { TitleCaseInput } from "@/components/ui/title-case-input";
import { FieldError, invalidClass } from "@/components/ui/form-errors";
import { MALAYSIAN_STATES } from "@/lib/utils/malaysian-states";
import { citiesOf, formatAddress, postcodesOf, type AddressParts } from "@/lib/utils/address";
import { cn } from "@/lib/utils/cn";

export type AddressErrors = Partial<Record<keyof AddressParts, string>>;

const selectClass =
  "h-9 w-full rounded-lg border border-input bg-card px-2 text-sm disabled:cursor-not-allowed disabled:opacity-50";

interface AddressFieldsProps {
  /** Prefix for the control ids: `${id}-details`, `${id}-state`, `${id}-city`, `${id}-postcode`. */
  id: string;
  value: AddressParts;
  onChange: (value: AddressParts, changed: (keyof AddressParts)[]) => void;
  errors?: AddressErrors;
  disabled?: boolean;
}

/**
 * The street part typed, then state, city and postcode picked in turn: the
 * cities listed are the chosen state's, the postcodes the chosen city's.
 */
export function AddressFields({ id, value, onChange, errors = {}, disabled }: AddressFieldsProps) {
  const cities = citiesOf(value.state);
  const postcodes = postcodesOf(value.state, value.city);
  // An older address may name a city the list does not have; keep it choosable.
  const cityOptions = value.city && !cities.includes(value.city) ? [value.city, ...cities] : cities;
  const postcodeOptions = value.postcode && !postcodes.includes(value.postcode) ? [value.postcode, ...postcodes] : postcodes;

  function chooseState(state: string) {
    onChange({ ...value, state, city: "", postcode: "" }, ["state", "city", "postcode"]);
  }

  function chooseCity(city: string) {
    const codes = postcodesOf(value.state, city);
    // A town with one postcode needs no second choice.
    onChange({ ...value, city, postcode: codes.length === 1 ? codes[0] : "" }, ["city", "postcode"]);
  }

  const preview = formatAddress(value);

  return (
    <div className="space-y-4">
      <div className="space-y-2">
        <Label htmlFor={`${id}-details`}>Address</Label>
        <TitleCaseInput
          id={`${id}-details`}
          disabled={disabled}
          placeholder="e.g. No 20, Jalan Megah 22, Taman Megah"
          aria-invalid={!!errors.details}
          className={invalidClass(errors.details)}
          value={value.details}
          onValueChange={(details) => onChange({ ...value, details }, ["details"])}
        />
        <FieldError message={errors.details} />
      </div>
      <div className="grid gap-4 sm:grid-cols-3">
        <div className="space-y-2">
          <Label htmlFor={`${id}-state`}>State</Label>
          <select
            id={`${id}-state`}
            disabled={disabled}
            aria-invalid={!!errors.state}
            className={cn(selectClass, invalidClass(errors.state))}
            value={value.state}
            onChange={(e) => chooseState(e.target.value)}
          >
            <option value="">Choose state</option>
            {MALAYSIAN_STATES.map((s) => <option key={s} value={s}>{s}</option>)}
          </select>
          <FieldError message={errors.state} />
        </div>
        <div className="space-y-2">
          <Label htmlFor={`${id}-city`}>City</Label>
          <select
            id={`${id}-city`}
            disabled={disabled || !value.state}
            aria-invalid={!!errors.city}
            className={cn(selectClass, invalidClass(errors.city))}
            value={value.city}
            onChange={(e) => chooseCity(e.target.value)}
          >
            <option value="">{value.state ? "Choose city" : "Choose state first"}</option>
            {cityOptions.map((c) => <option key={c} value={c}>{c}</option>)}
          </select>
          <FieldError message={errors.city} />
        </div>
        <div className="space-y-2">
          <Label htmlFor={`${id}-postcode`}>Postcode</Label>
          <select
            id={`${id}-postcode`}
            disabled={disabled || !value.city}
            aria-invalid={!!errors.postcode}
            className={cn(selectClass, invalidClass(errors.postcode))}
            value={value.postcode}
            onChange={(e) => onChange({ ...value, postcode: e.target.value }, ["postcode"])}
          >
            <option value="">{value.city ? "Choose postcode" : "Choose city first"}</option>
            {postcodeOptions.map((p) => <option key={p} value={p}>{p}</option>)}
          </select>
          <FieldError message={errors.postcode} />
        </div>
      </div>
      {preview && value.state && value.city && value.postcode && (
        <p className="text-xs text-muted-foreground">Saved as: {preview}</p>
      )}
    </div>
  );
}
