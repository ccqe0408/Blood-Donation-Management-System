import 'package:cloud_firestore/cloud_firestore.dart';

/// A donor saying something is wrong with one of their donation records
/// (donationReports/{recordId}). Answered in the web console; staff on site
/// only see it. Format: docs/donation-reports-contract.md.
class DonationReport {
  final String message;
  final String status;
  final DateTime? dueAt;
  const DonationReport({required this.message, required this.status, this.dueAt});

  bool get open => status != 'resolved';

  String get statusLabel => switch (status) {
        'processing' => 'Being looked into',
        'more_time' => 'More time needed',
        'resolved' => 'Answered',
        _ => 'Waiting for a reply',
      };

  factory DonationReport.fromData(Map<String, dynamic> data) => DonationReport(
        message: data['message'] ?? '',
        status: data['status'] ?? 'submitted',
        dueAt: (data['dueAt'] as Timestamp?)?.toDate(),
      );
}
