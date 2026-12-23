import { describe, it, expect } from "vitest";
import { joinList, sameName, tidySpaces, titleCaseLowercaseWords } from "@/lib/utils/text";

describe("tidySpaces", () => {
  it("trims the ends and joins runs of spaces", () => {
    expect(tidySpaces("  Hospital   Selayang \n")).toBe("Hospital Selayang");
  });
});

describe("sameName", () => {
  it("ignores case and spacing", () => {
    expect(sameName("COLUMBIA  Asia", "columbia asia ")).toBe(true);
    expect(sameName("Columbia Asia", "Columbia Asia Seremban")).toBe(false);
  });
});

describe("titleCaseLowercaseWords", () => {
  it("capitalises only all-lowercase words", () => {
    expect(titleCaseLowercaseWords("hospital tasek")).toBe("Hospital Tasek");
    expect(titleCaseLowercaseWords("KPJ ampang puteri")).toBe("KPJ Ampang Puteri");
    expect(titleCaseLowercaseWords("no 20, jalan megah 22, 81300 skudai")).toBe("No 20, Jalan Megah 22, 81300 Skudai");
    expect(titleCaseLowercaseWords("McDonald's (centre court)")).toBe("McDonald's (Centre Court)");
  });
});

describe("joinList", () => {
  it("joins with commas and a final and", () => {
    expect(joinList(["A+"])).toBe("A+");
    expect(joinList(["A+", "B+", "O-"])).toBe("A+, B+ and O-");
    expect(joinList(["A+", "O-"], "dan")).toBe("A+ dan O-");
  });
});
