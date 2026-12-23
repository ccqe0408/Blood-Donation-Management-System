import { describe, it, expect } from "vitest";
import { compact, formatId, maskId } from "@/lib/utils/donor-identity";

describe("donor identity", () => {
  it("shows a MyKad as printed on the card, or hides all but its last four digits", () => {
    expect(formatId("900101145678")).toBe("900101-14-5678");
    expect(maskId("900101145678")).toBe("******-**-5678");
  });

  it("hides all but the last four characters of a passport", () => {
    expect(formatId("A12345678")).toBe("A12345678");
    expect(maskId("A12345678")).toBe("*****5678");
    expect(maskId("A12")).toBe("A12");
  });

  it("compares numbers without dashes, spaces or case", () => {
    expect(compact("900101-14-5678")).toBe("900101145678");
    expect(compact("bd1a2b3c")).toBe(compact("BD-1A2B3C"));
    expect(compact("bd 1a2b3c")).toBe("BD1A2B3C");
  });
});
