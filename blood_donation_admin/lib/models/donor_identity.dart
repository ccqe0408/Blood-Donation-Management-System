/// How a donor's identity number and Blood No are shown and searched.
///
/// MyKad numbers are stored as 12 digits and passports in capitals; Blood
/// Nos are `BD-` and six hex digits. Staff type them however they read them
/// off the card, with dashes, spaces or in small letters.
class DonorIdentity {
  DonorIdentity._();

  static final _separators = RegExp(r'[\s\-]');
  static final _myKad = RegExp(r'^\d{12}$');

  static bool isMyKad(String id) => _myKad.hasMatch(id);

  /// A MyKad number as printed on the card: 900101-14-5678. Anything else is
  /// returned as it is.
  static String format(String id) =>
      isMyKad(id) ? '${id.substring(0, 6)}-${id.substring(6, 8)}-${id.substring(8)}' : id;

  /// Only the last four characters left readable, enough to check against the
  /// card in the donor's hand without the full number on screen (PDPA).
  static String mask(String id) {
    if (id.isEmpty) return id;
    if (isMyKad(id)) return '******-**-${id.substring(8)}';
    if (id.length <= 4) return id;
    return '${'*' * (id.length - 4)}${id.substring(id.length - 4)}';
  }

  /// [query] as an IC or passport number is stored: no dashes or spaces, in
  /// capitals.
  static String idQuery(String query) => query.replaceAll(_separators, '').toUpperCase();

  /// [query] as a Blood No is stored, or null if it cannot be one.
  static String? bloodNoQuery(String query) {
    final q = idQuery(query);
    if (!q.startsWith('BD')) return null;
    return 'BD-${q.substring(2)}';
  }
}
