import '../../../models/appeal_model.dart';
import '../../../models/blood_collection.dart';

enum DashboardAlertKind { appeal, collection }

class DashboardAlert {
  final DashboardAlertKind kind;
  final String message;
  /// The appeal an appeal alert is about.
  final String? appealId;
  const DashboardAlert({required this.kind, required this.message, this.appealId});
}

/// Open appeals first, most urgent first and then by deadline; then each blood type whose
/// collection over the last [BloodCollection.windowDays] days is low - unless
/// an open appeal already asks for that type, as on the web console.
List<DashboardAlert> dashboardAlerts({
  required Iterable<Map<String, dynamic>> records,
  required Iterable<AppealModel> appeals,
  required DateTime now,
}) {
  final open = appeals.where((a) => a.isOpen(now)).toList()..sort(AppealModel.byUrgency);
  final appealed = {for (final a in open) a.bloodType};
  final totals = BloodCollection.totals(records, now);
  return [
    for (final a in open)
      DashboardAlert(
        kind: DashboardAlertKind.appeal,
        appealId: a.id,
        message: '${a.bloodType} appeal at ${a.hospital}: ${a.unitsCollected} of ${a.unitsNeeded} units donated.',
      ),
    for (final type in BloodCollection.types)
      if (!appealed.contains(type) && BloodCollection.level(type, totals[type]!) == CollectionLevel.low)
        DashboardAlert(
          kind: DashboardAlertKind.collection,
          message: '$type collection is low: ${totals[type]} of ${BloodCollection.targetMl[type]} ml '
              'in the last ${BloodCollection.windowDays} days.',
        ),
  ];
}
