"use client";
import { useState } from "react";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { searchPlaces, type PlaceResult } from "@/lib/data/geocode";
import { friendlyError } from "@/lib/utils/errors";

/** Finds an address and hands back the chosen place, so the map pin matches the address. */
export function AddressSearch({ onPick }: { onPick: (place: PlaceResult) => void }) {
  const [text, setText] = useState("");
  const [results, setResults] = useState<PlaceResult[] | null>(null);
  const [searching, setSearching] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function search() {
    if (!text.trim()) return;
    setSearching(true);
    setError(null);
    try {
      setResults(await searchPlaces(text));
    } catch (err) {
      setError(friendlyError(err, "Address search failed."));
      setResults(null);
    } finally {
      setSearching(false);
    }
  }

  return (
    <div className="space-y-2">
      <Label htmlFor="addressSearch">Search address</Label>
      <div className="flex gap-2">
        <Input
          id="addressSearch"
          placeholder="e.g. Mid Valley Megamall, Kuala Lumpur"
          value={text}
          onChange={(e) => setText(e.target.value)}
          onKeyDown={(e) => {
            // Enter searches here instead of submitting the event form.
            if (e.key === "Enter") { e.preventDefault(); search(); }
          }}
        />
        <Button type="button" variant="outline" onClick={search} disabled={searching || !text.trim()}>
          {searching ? "Searching…" : "Search"}
        </Button>
      </div>
      {error && <p className="text-xs text-destructive">{error}</p>}
      {results && results.length === 0 && (
        <p className="text-xs text-muted-foreground">No place found. Try a shorter address, or tap the map instead.</p>
      )}
      {results && results.length > 0 && (
        <ul className="rounded-md border divide-y text-sm">
          {results.map((r) => (
            <li key={`${r.lat},${r.lng}`}>
              <button
                type="button"
                className="w-full px-3 py-2 text-left hover:bg-secondary"
                onClick={() => { onPick(r); setResults(null); }}
              >
                {r.label}
              </button>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
