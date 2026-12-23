/** Trims the ends and turns every run of spaces into one: what names and addresses are saved as. */
export function tidySpaces(text: string): string {
  return text.trim().replace(/\s+/g, " ");
}

/** Whether two names are the same place, ignoring case and spacing (COLUMBIA and Columbia are one). */
export function sameName(a: string, b: string): boolean {
  return tidySpaces(a).toLowerCase() === tidySpaces(b).toLowerCase();
}

/**
 * Capitalises the first letter of each all-lowercase word ("hospital tasek" →
 * "Hospital Tasek"). A word with any capital in it is left as typed, so KPJ,
 * HKL and McDonald's keep their own spelling.
 */
export function titleCaseLowercaseWords(text: string): string {
  return text.replace(/\S+/g, (word) => {
    if (word !== word.toLowerCase()) return word;
    return word.replace(/\p{Ll}/u, (letter) => letter.toUpperCase());
  });
}

/** "A+", "A+ and B+", "A+, B+ and O-". */
export function joinList(items: string[], and = "and"): string {
  if (items.length <= 1) return items.join("");
  return `${items.slice(0, -1).join(", ")} ${and} ${items[items.length - 1]}`;
}

/**
 * Numbers like APL-2026-0012 for records, counted per year in the order they
 * were created (ties by id), so they stay the same every time they are worked out.
 */
export function sequenceNumbers(items: { id: string; createdAt: string }[], prefix: string): Map<string, string> {
  const sorted = [...items].sort((a, b) => a.createdAt.localeCompare(b.createdAt) || a.id.localeCompare(b.id));
  const perYear = new Map<number, number>();
  const numbers = new Map<string, string>();
  for (const item of sorted) {
    const year = new Date(item.createdAt).getFullYear();
    const n = (perYear.get(year) ?? 0) + 1;
    perYear.set(year, n);
    numbers.set(item.id, `${prefix}-${year}-${String(n).padStart(4, "0")}`);
  }
  return numbers;
}

/** "APL-2026-0012" → "APL-0012", for tight lists that show the date beside it. */
export const shortNumber = (n: string | undefined) => (n ? n.replace(/^([A-Z]+)-\d{4}-/, "$1-") : "");
