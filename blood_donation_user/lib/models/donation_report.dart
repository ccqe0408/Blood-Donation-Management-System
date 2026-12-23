import 'package:cloud_firestore/cloud_firestore.dart';

/// One step of a report: sent, being looked at, given more time, answered.
class ReportStep {
  final String kind;
  final String text;
  final DateTime? at;
  final DateTime? dueAt;

  /// On an answer: 'corrected' or 'confirmed'.
  final String? outcome;
  const ReportStep({required this.kind, this.text = '', this.at, this.dueAt, this.outcome});

  factory ReportStep.fromMap(Map<String, dynamic> data) => ReportStep(
        kind: data['kind'] ?? '',
        text: data['text'] ?? '',
        at: (data['at'] as Timestamp?)?.toDate(),
        dueAt: (data['dueAt'] as Timestamp?)?.toDate(),
        outcome: data['outcome'],
      );
}

/// A donor saying something is wrong with one of their donation records, and
/// how far the blood bank has got with it (docs/donation-reports-contract.md).
class DonationReport {
  static const maxLength = 500;

  /// 'submitted', 'processing', 'more_time' or 'resolved'.
  final String status;
  final DateTime? dueAt;
  final List<ReportStep> log;
  const DonationReport({required this.status, this.dueAt, this.log = const []});

  bool get resolved => status == 'resolved';

  factory DonationReport.fromMap(Map<String, dynamic> data) => DonationReport(
        status: data['status'] ?? 'submitted',
        dueAt: (data['dueAt'] as Timestamp?)?.toDate(),
        log: [
          for (final step in data['log'] as List<dynamic>? ?? const [])
            if (step is Map) ReportStep.fromMap(Map<String, dynamic>.from(step)),
        ],
      );

  /// When the blood bank should have answered: the end (Malaysian time) of the
  /// third working day after [sent]; weekends do not count.
  static DateTime dueDate(DateTime sent) {
    final local = sent.toUtc().add(const Duration(hours: 8));
    var day = DateTime.utc(local.year, local.month, local.day);
    var left = 3;
    while (left > 0) {
      day = day.add(const Duration(days: 1));
      if (day.weekday != DateTime.saturday && day.weekday != DateTime.sunday) left--;
    }
    return day.add(const Duration(hours: 23, minutes: 59, seconds: 59)).subtract(const Duration(hours: 8));
  }
}
