import { describe, expect, it } from "vitest";
import { addressErrors, citiesOf, formatAddress, parseAddress, placesOfPostcode, postcodesOf } from "@/lib/utils/address";
import { MALAYSIAN_STATES } from "@/lib/utils/malaysian-states";

describe("postcode lists", () => {
  it("has cities for every state, and postcodes for each city", () => {
    for (const state of MALAYSIAN_STATES) expect(citiesOf(state).length).toBeGreaterThan(0);
    expect(citiesOf("Johor")).toContain("Kulai");
    expect(citiesOf("Johor")).not.toContain("Shah Alam");
    // Pos Malaysia files Skudai (81300) under its post office town, Johor Bahru.
    expect(postcodesOf("Johor", "Johor Bahru")).toContain("81300");
    expect(postcodesOf("Selangor", "Johor Bahru")).toEqual([]);
  });

  it("finds the town a postcode belongs to, including shared ones", () => {
    expect(placesOfPostcode("81300")).toEqual([{ state: "Johor", city: "Johor Bahru" }]);
    expect(placesOfPostcode("86400").map((p) => p.city).sort()).toEqual(["Batu Pahat", "Parit Raja"]);
    expect(placesOfPostcode("00000")).toEqual([]);
  });
});

describe("formatAddress", () => {
  it("puts the parts in the usual order", () => {
    expect(formatAddress({ details: " No 20,  Jalan Megah 22, Taman Megah, ", state: "Johor", city: "Skudai", postcode: "81300" }))
      .toBe("No 20, Jalan Megah 22, Taman Megah, 81300 Skudai, Johor");
  });
});

describe("parseAddress", () => {
  it("reads the parts from an address with a postcode", () => {
    expect(parseAddress("No 20, Jalan Megah 22, Taman Megah, 80100 Johor Bahru, Johor, Malaysia")).toEqual({
      details: "No 20, Jalan Megah 22, Taman Megah", state: "Johor", city: "Johor Bahru", postcode: "80100",
    });
  });

  it("picks the town named in the text when a postcode has two", () => {
    expect(parseAddress("Jalan Kluang, 86400 Parit Raja, Johor").city).toBe("Parit Raja");
  });

  it("keeps the whole text when there is no known postcode", () => {
    expect(parseAddress("Mid Valley Megamall, Kuala Lumpur")).toEqual({
      details: "Mid Valley Megamall, Kuala Lumpur", state: "Kuala Lumpur", city: "", postcode: "",
    });
  });
});

describe("addressErrors", () => {
  it("says what to choose next", () => {
    expect(addressErrors({ details: "", state: "", city: "", postcode: "" })).toEqual({
      details: expect.stringMatching(/street/), state: "Choose the state.",
      city: "Choose the state first, then the city.", postcode: "Choose the city first, then the postcode.",
    });
  });
});
