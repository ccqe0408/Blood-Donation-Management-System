import 'package:flutter/material.dart';
import '../../../shared/cplus.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/stream_view.dart';

class AlertsScreen extends StatelessWidget {
  /// Opens on the collection tab, from a low-collection alert.
  final bool showCollection;
  const AlertsScreen({super.key, this.showCollection = false});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      initialIndex: showCollection ? 1 : 0,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Alerts'),
          bottom: const TabBar(tabs: [Tab(text: 'Appeals'), Tab(text: 'Blood collection')]),
        ),
        body: const TabBarView(children: [_AppealsTab(), _CollectionTab()]),
      ),
    );
  }
}

class _AppealsTab extends StatelessWidget {
  const _AppealsTab();

  @override
  Widget build(BuildContext context) {
    return StreamView<List<AppealModel>>(
      stream: () => context.read<AppealRepository>().openAppealsStream(),
      builder: (context, appeals) {
        final now = DateTime.now();
        final active = appeals.where((a) => a.isOpen(now)).toList()..sort(AppealModel.byUrgency);
        if (active.isEmpty) {
          return const Center(child: Text('No active appeals.', style: TextStyle(color: AppTheme.textSecondary)));
        }
        return ListView(padding: const EdgeInsets.all(16), children: [
          for (final appeal in active)
            CPlusCard(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: ListTile(
                leading: BloodTypeTag(appeal.bloodType, urgent: appeal.urgency == 'critical'),
                title: Text(appeal.hospital),
                subtitle: Text('${appeal.urgencyLabel} · ${appeal.unitsCollected} of ${appeal.unitsNeeded} units donated'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/appeals/${appeal.id}'),
              ),
            ),
        ]);
      },
    );
  }
}

/// Collection per blood type over the last [BloodCollection.windowDays] days
/// against each type's target.
class _CollectionTab extends StatelessWidget {
  const _CollectionTab();

  @override
  Widget build(BuildContext context) {
    final from = BloodCollection.windowStart(DateTime.now());
    return StreamView<QuerySnapshot<Map<String, dynamic>>>(
      stream: () => FirebaseFirestore.instance
          .collection('donationRecords')
          .where('donationDate', isGreaterThanOrEqualTo: Timestamp.fromDate(from))
          .snapshots(),
      builder: (c, records) {
        final totals = BloodCollection.totals(records.docs.map((d) => d.data()), DateTime.now());
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: Text(
                'Blood collected in the last ${BloodCollection.windowDays} days (the shelf life of red cells), '
                'against a target for each type. This is collection, not stock in the blood bank.',
                style: TextStyle(color: AppTheme.textSecondary, fontSize: 12),
              ),
            ),
            ...BloodCollection.types.map((t) {
              final vol = totals[t]!;
              final target = BloodCollection.targetMl[t]!;
              final (color, label) = switch (BloodCollection.level(t, vol)) {
                CollectionLevel.low => (AppTheme.error, 'Low'),
                CollectionLevel.medium => (AppTheme.wait, 'Medium'),
                CollectionLevel.sufficient => (AppTheme.ok, 'Sufficient'),
              };
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: BloodTypeTag(t),
                  title: Text('$vol of $target ml'),
                  subtitle: Text('${BloodCollection.percent(t, vol).toStringAsFixed(0)}% of target'),
                  trailing: StatusChip(label: label, color: color),
                ),
              );
            }),
          ],
        );
      },
    );
  }
}
