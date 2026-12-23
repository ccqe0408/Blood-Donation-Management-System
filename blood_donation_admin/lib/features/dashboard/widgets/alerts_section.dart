import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/stream_view.dart';
import '../utils/dashboard_alerts.dart';

/// Appeals still asking for donors, most urgent first: what staff see.
class OpenAppealsSection extends StatelessWidget {
  const OpenAppealsSection({super.key});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader('Appeals', action: 'View all', onAction: () => context.go('/appeals')),
        CPlusCard(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: StreamView<List<AppealModel>>(
            stream: () => context.read<AppealRepository>().openAppealsStream(),
            builder: (context, appeals) => _AlertList(
                dashboardAlerts(records: const [], appeals: appeals, now: DateTime.now()).where((a) => a.kind == DashboardAlertKind.appeal).toList()),
          ),
        ),
      ]);
}

/// What needs attention beyond today's events: appeals still asking for
/// donors, then blood types collected too little of. Each opens what it is about.
class AlertsSection extends StatelessWidget {
  const AlertsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final from = BloodCollection.windowStart(DateTime.now());
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader('Appeals and alerts', action: 'View all', onAction: () => context.push('/today/alerts')),
      // Donations and appeals are listened to separately, so a new appeal shows
      // at once rather than waiting for the next donation to be recorded.
      CPlusCard(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: StreamView<List<AppealModel>>(
          stream: () => context.read<AppealRepository>().openAppealsStream(),
          builder: (context, appeals) => StreamView<QuerySnapshot<Map<String, dynamic>>>(
            stream: () => FirebaseFirestore.instance
                .collection('donationRecords')
                .where('donationDate', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
                .snapshots(),
            builder: (context, records) =>
                _AlertList(dashboardAlerts(records: records.docs.map((d) => d.data()), appeals: appeals, now: DateTime.now())),
          ),
        ),
      ),
    ]);
  }
}

class _AlertList extends StatelessWidget {
  final List<DashboardAlert> alerts;
  const _AlertList(this.alerts);

  static const _shown = 5;

  @override
  Widget build(BuildContext context) {
    if (alerts.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(18),
        child: Text('Nothing needs attention.', style: TextStyle(color: AppTheme.textSecondary)),
      );
    }
    return Column(children: [
      for (final (i, a) in alerts.take(_shown).indexed) ...[
        if (i > 0) const Divider(indent: 18, endIndent: 18),
        ListTile(
          dense: true,
          leading: Icon(a.kind == DashboardAlertKind.appeal ? Icons.emergency : Icons.bloodtype, color: AppTheme.crimson),
          title: Text(a.message, style: const TextStyle(fontSize: 14, color: AppTheme.ink)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => context.push(a.kind == DashboardAlertKind.appeal ? '/appeals/${a.appealId}' : '/today/alerts?tab=collection'),
        ),
      ],
    ]);
  }
}
