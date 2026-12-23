/// Reading a MyKad number, YYMMDD-PB-###G: the first six digits are the
/// holder's date of birth.
class MyKad {
  /// The date of birth in [ic] (12 digits, no dashes), or null when the
  /// digits are not a real date. Only two digits give the year, so a year that
  /// would make the holder under 10 at [now] is taken from the 1900s: no one
  /// that young signs up to give blood.
  static DateTime? dateOfBirth(String ic, {DateTime? now}) {
    if (!RegExp(r'^\d{12}$').hasMatch(ic)) return null;
    final yy = int.parse(ic.substring(0, 2));
    final month = int.parse(ic.substring(2, 4));
    final day = int.parse(ic.substring(4, 6));
    final today = now ?? DateTime.now();
    final year = 2000 + yy <= today.year - 10 ? 2000 + yy : 1900 + yy;
    final date = DateTime(year, month, day);
    // DateTime rolls 31 Feb over into March; a real date comes back unchanged.
    if (date.month != month || date.day != day) return null;
    return date;
  }
}
