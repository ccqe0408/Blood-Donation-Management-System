import { describe, expect, it, vi } from "vitest";
import { searchPlaces } from "@/lib/data/geocode";

const reply = (body: unknown, ok = true) => vi.fn<(url: string, init?: RequestInit) => Promise<Response>>(async () => ({ ok, status: ok ? 200 : 503, json: async () => body }) as Response);

describe("searchPlaces", () => {
  it("searches Malaysia only and returns usable places", async () => {
    const fetchFn = reply([
      { display_name: "Mid Valley Megamall, Kuala Lumpur", lat: "3.1179", lon: "101.6772" },
      { display_name: "", lat: "1", lon: "2" },
      { display_name: "Broken", lat: "x", lon: "101" },
    ]);

    const places = await searchPlaces("  Mid Valley ", fetchFn as unknown as typeof fetch);

    expect(places).toEqual([{ label: "Mid Valley Megamall, Kuala Lumpur", lat: 3.1179, lng: 101.6772 }]);
    const url = new URL(fetchFn.mock.calls[0][0]);
    expect(url.searchParams.get("q")).toBe("Mid Valley");
    expect(url.searchParams.get("countrycodes")).toBe("my");
  });

  it("does not search for an empty box", async () => {
    const fetchFn = reply([]);
    expect(await searchPlaces("   ", fetchFn as unknown as typeof fetch)).toEqual([]);
    expect(fetchFn).not.toHaveBeenCalled();
  });

  it("reports a failed search", async () => {
    await expect(searchPlaces("KLCC", reply(null, false) as unknown as typeof fetch)).rejects.toThrow("Address search failed (503).");
  });
});
