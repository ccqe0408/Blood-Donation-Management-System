import { describe, it, expect, vi } from "vitest";
import { searchAll, type SearchItem } from "@/lib/data/global-search";
import { passwordProblem } from "@/lib/data/my-account";
import { isInnerPage } from "@/components/nav/breadcrumb";

vi.mock("@/lib/firebase/client", () => ({ firestore: {}, firebaseAuth: {}, firebaseApp: {} }));

const items: SearchItem[] = [
  { kind: "donor", id: "u1", title: "Siti Aminah", detail: "BD-1A2B3C · O+", href: "/donors/view?id=u1", numbers: ["BD-1A2B3C"], icPassport: "900101-14-5678" },
  { kind: "donor", id: "u2", title: "Ali", detail: "BD-9Z9Z9Z · A+", href: "/donors/view?id=u2", numbers: ["BD-9Z9Z9Z"], icPassport: "880202-10-1234" },
  { kind: "donation", id: "r1", title: "DON-2026-0012", detail: "Ali · 1 Dec 2026", href: "/donations?record=r1", numbers: ["DON-2026-0012"] },
  { kind: "appeal", id: "a1", title: "APL-2026-0003 · O- · Hospital Kuala Lumpur", detail: "", href: "/emergency/view?id=a1", numbers: ["APL-2026-0003"] },
  { kind: "event", id: "e1", title: "EVT-2026-0005 · Campus Drive", detail: "", href: "/events/view?id=e1", numbers: ["EVT-2026-0005"] },
];
const found = (q: string) => searchAll(items, q).flatMap((g) => g.items.map((i) => i.id));

describe("searchAll", () => {
  it("finds donors by name, IC last 4 and blood number, typed any way", () => {
    expect(found("siti")).toEqual(["u1"]);
    expect(found("5678")).toEqual(["u1"]);
    expect(found("bd1a2b")).toEqual(["u1"]);
  });

  it("finds records, appeals and events by number, without dashes", () => {
    expect(found("DON-2026-0012")).toEqual(["r1"]);
    expect(found("apl20260003")).toEqual(["a1"]);
    expect(found("evt-2026-0005")).toEqual(["e1"]);
    expect(found("kuala lumpur")).toEqual(["a1"]);
  });

  it("groups results in a fixed order and waits for 2 characters", () => {
    expect(searchAll(items, "a").length).toBe(0);
    expect(searchAll(items, "ali").map((g) => g.label)).toEqual(["Donors"]);
    expect(searchAll(items, "2026").map((g) => g.label)).toEqual(["Donation Records", "Appeals", "Events"]);
  });
});

describe("passwordProblem", () => {
  it("needs 8 characters with a letter and a number", () => {
    expect(passwordProblem("abc12")).toBe("Use at least 8 characters.");
    expect(passwordProblem("abcdefgh")).toBe("Use at least one letter and one number.");
    expect(passwordProblem("12345678")).toBe("Use at least one letter and one number.");
    expect(passwordProblem("blood2026")).toBeNull();
  });
});

describe("isInnerPage", () => {
  it("shows the path only on pages inside a list", () => {
    expect(isInnerPage("/emergency/view")).toBe(true);
    expect(isInnerPage("/events/edit/")).toBe(true);
    expect(isInnerPage("/emergency")).toBe(false);
    expect(isInnerPage("/")).toBe(false);
  });
});
