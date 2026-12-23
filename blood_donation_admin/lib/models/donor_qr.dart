import 'dart:convert';

/// What a scanned donor QR code says: the donor's id, or why it is refused.
class DonorQr {
  /// How old a code may be. The donor app changes it every 30 seconds, so only
  /// a screenshot or a phone clock far off is ever this old.
  static const maxAge = Duration(minutes: 10);

  final String? userId;
  final String? problem;
  const DonorQr._(this.userId, this.problem);

  static DonorQr read(String raw, DateTime now) {
    Map<String, dynamic>? data;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) data = decoded;
    } on FormatException {
      // Not JSON at all: reported below as "not a donor QR code".
    }
    final userId = data?['userId'];
    if (userId is! String || userId.isEmpty) return const DonorQr._(null, 'This is not a donor QR code.');
    final issuedAt = data!['issuedAt'];
    if (issuedAt is! int || now.difference(DateTime.fromMillisecondsSinceEpoch(issuedAt)).abs() > maxAge) {
      return const DonorQr._(null, 'This QR code is out of date, possibly a screenshot. Ask the donor to open My QR Code in the app.');
    }
    return DonorQr._(userId, null);
  }
}
