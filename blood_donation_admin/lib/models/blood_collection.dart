import 'package:cloud_firestore/cloud_firestore.dart';
import 'donation_record_model.dart';

enum CollectionLevel { low, medium, sufficient }

/// How much of each blood type was collected recently, against a target per
/// type. This is collection, not stock: the system does not track blood issued
/// or discarded. The window is the shelf life of red cells (35 days), so the
/// figure does not drop to zero on the 1st of each month.
class BloodCollection {
  static const windowDays = 35;

  /// Target per [windowDays], in ml, set roughly by each type's share of the
  /// Malaysian population (O and B most common, Rh-negative under 1%), with at
  /// least one 450 ml bag for every type.
  static const targetMl = <String, int>{
    'O+': 9000, 'B+': 7200, 'A+': 6300, 'AB+': 1800,
    'O-': 900, 'A-': 450, 'B-': 450, 'AB-': 450,
  };

  static const types = ['O+', 'O-', 'A+', 'A-', 'B+', 'B-', 'AB+', 'AB-'];

  /// The first day counted at [now]: today and the 34 days before it.
  static DateTime windowStart(DateTime now) => DateTime(now.year, now.month, now.day - (windowDays - 1));

  /// Counted ml per blood type in [records] (raw donationRecords data) that
  /// fall inside the window at [now].
  static Map<String, int> totals(Iterable<Map<String, dynamic>> records, DateTime now) {
    final from = windowStart(now);
    final totals = {for (final t in types) t: 0};
    for (final r in records) {
      if (!DonationRecordModel.counts(r)) continue;
      final date = r['donationDate'];
      final type = r['bloodType'];
      final ml = r['volumeMl'];
      if (date is! Timestamp || date.toDate().isBefore(from)) continue;
      if (type is String && totals.containsKey(type) && ml is num) totals[type] = totals[type]! + ml.toInt();
    }
    return totals;
  }

  /// Share of the target collected, 0 to 100.
  static double percent(String type, int ml) => (ml / (targetMl[type] ?? 1) * 100).clamp(0.0, 100.0);

  static CollectionLevel level(String type, int ml) {
    final pct = percent(type, ml);
    if (pct <= 40) return CollectionLevel.low;
    if (pct <= 70) return CollectionLevel.medium;
    return CollectionLevel.sufficient;
  }
}
