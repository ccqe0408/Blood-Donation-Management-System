/**
 * How a donor's identity number and Blood No are shown and searched, as in the
 * admin app (lib/models/donor_identity.dart). MyKad numbers are stored as 12
 * digits and passports in capitals; Blood Nos are `BD-` and six hex digits.
 * Staff type them however they read them off the card.
 */

const MY_KAD = /^\d{12}$/;

export function isMyKad(id: string): boolean {
  return MY_KAD.test(id);
}

/** A MyKad number as printed on the card: 900101-14-5678. Anything else is returned as it is. */
export function formatId(id: string): string {
  return isMyKad(id) ? `${id.slice(0, 6)}-${id.slice(6, 8)}-${id.slice(8)}` : id;
}

/**
 * Only the last four characters left readable, enough to check against the
 * card in the donor's hand without the full number on screen (PDPA).
 */
export function maskId(id: string): string {
  if (isMyKad(id)) return `******-**-${id.slice(8)}`;
  if (id.length <= 4) return id;
  return `${"*".repeat(id.length - 4)}${id.slice(-4)}`;
}

/** [text] with dashes and spaces taken out, in capitals, so "bd-1a 2b3c" compares equal to "BD1A2B3C". */
export function compact(text: string): string {
  return text.replace(/[\s-]/g, "").toUpperCase();
}

/**
 * The date of birth a MyKad number starts with (YYMMDD), as an ISO date, or
 * null when it is not a MyKad or not a real date. A two-digit year after this
 * year's is taken as the 1900s (a donor cannot be born in the future).
 */
export function myKadBirthDate(id: string, now: Date = new Date()): string | null {
  if (!isMyKad(id)) return null;
  const yy = Number(id.slice(0, 2));
  const month = Number(id.slice(2, 4));
  const day = Number(id.slice(4, 6));
  const year = yy > now.getFullYear() % 100 ? 1900 + yy : 2000 + yy;
  const d = new Date(Date.UTC(year, month - 1, day));
  if (d.getUTCMonth() !== month - 1 || d.getUTCDate() !== day) return null;
  return d.toISOString();
}
