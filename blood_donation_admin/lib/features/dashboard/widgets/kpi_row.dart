import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../shared/cplus.dart';

class KpiRow extends StatelessWidget {
  const KpiRow({super.key});

  @override
  Widget build(BuildContext context) {
    final firestore = FirebaseFirestore.instance;
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final startOfMonth = DateTime(now.year, now.month, 1);

    // The dashboard's one dark card: the four figures that answer
    // "what is happening today", set large and light (DESIGN.md).
    return OverviewHero(
      cells: [
        StreamBuilder<QuerySnapshot>(
          stream: firestore.collection('donationRecords')
              .where('donationDate', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
              .snapshots(),
          builder: (c, s) => OverviewFigure(
            label: 'Donations today',
            value: s.hasData ? '${s.data!.docs.where((d) => DonationRecordModel.counts(d.data() as Map<String, dynamic>)).length}' : null,
          ),
        ),
        StreamBuilder<QuerySnapshot>(
          stream: firestore.collection('donationRecords')
              .where('donationDate', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfMonth))
              .snapshots(),
          builder: (c, s) {
            int total = 0;
            for (final d in s.data?.docs ?? []) {
              final data = d.data() as Map<String, dynamic>;
              if (!DonationRecordModel.counts(data)) continue;
              final v = data['volumeMl'];
              if (v is num) total += v.toInt();
            }
            return OverviewFigure(
              label: 'Collected this month',
              value: s.hasData ? (total >= 1000 ? (total / 1000).toStringAsFixed(1) : '$total') : null,
              unit: total >= 1000 ? 'L' : 'ml',
            );
          },
        ),
        StreamBuilder<QuerySnapshot>(
          // Events that have not ended before today; split by day below, since
          // the stored status never moves on as time passes.
          stream: firestore.collection('events')
              .where('endTime', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
              .snapshots(),
          builder: (c, s) {
            final counts = eventDayCounts(s.data?.docs.map((d) => d.data() as Map<String, dynamic>) ?? const [], now);
            return OverviewFigure(
              label: 'Events today',
              value: s.hasData ? '${counts.today}' : null,
              note: counts.upcoming > 0 ? '${counts.upcoming} upcoming' : null,
            );
          },
        ),
        StreamBuilder<QuerySnapshot>(
          stream: firestore.collection('emergencyAppeals')
              .where('status', isEqualTo: 'active')
              .snapshots(),
          builder: (c, s) {
            final n = AppealModel.countActive(s.data?.docs.map((d) => AppealModel.fromFirestore(d)) ?? const [], DateTime.now());
            return OverviewFigure(
              label: 'Active appeals',
              value: s.hasData ? '$n' : null,
              accent: n > 0,
            );
          },
        ),
      ],
    );
  }
}

/// Events not cancelled that run at some point today, and those that start
/// after today, from raw event data.
({int today, int upcoming}) eventDayCounts(Iterable<Map<String, dynamic>> events, DateTime now) {
  final startOfDay = DateTime(now.year, now.month, now.day);
  final startOfTomorrow = DateTime(now.year, now.month, now.day + 1);
  var today = 0, upcoming = 0;
  for (final e in events) {
    final start = e['startTime'], end = e['endTime'];
    if (e['status'] == 'cancelled' || start is! Timestamp || end is! Timestamp) continue;
    if (!start.toDate().isBefore(startOfTomorrow)) {
      upcoming++;
    } else if (!end.toDate().isBefore(startOfDay)) {
      today++;
    }
  }
  return (today: today, upcoming: upcoming);
}

/// The four overview figures in a 2 x 2 grid on the dark card, separated by
/// night hairlines.
class OverviewHero extends StatelessWidget {
  final List<Widget> cells;
  const OverviewHero({super.key, required this.cells});

  @override
  Widget build(BuildContext context) {
    const line = BorderSide(color: AppTheme.nightHairline);
    return HeroCard(
      padding: const EdgeInsets.all(6),
      child: Table(
        border: const TableBorder(horizontalInside: line, verticalInside: line),
        children: [
          TableRow(children: [cells[0], cells[1]]),
          TableRow(children: [cells[2], cells[3]]),
        ],
      ),
    );
  }
}

/// One figure on the overview card: label, large light number, one note.
/// A dash while loading, never a misleading 0.
class OverviewFigure extends StatelessWidget {
  final String label;
  final String? value;
  final String? unit;
  final String? note;
  final bool accent;
  const OverviewFigure({super.key, required this.label, required this.value, this.unit, this.note, this.accent = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.nightMuted)),
        const SizedBox(height: 10),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(
            value ?? '–',
            style: TextStyle(
              fontSize: 36, fontWeight: FontWeight.w300, height: 1, letterSpacing: -1.4,
              color: accent ? AppTheme.nightRose : Colors.white,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (unit != null && value != null) ...[
            const SizedBox(width: 4),
            Text(unit!, style: const TextStyle(fontSize: 14, color: AppTheme.nightMuted)),
          ],
        ]),
        const SizedBox(height: 8),
        Text(note ?? ' ', style: const TextStyle(fontSize: 12, color: AppTheme.nightMuted)),
      ]),
    );
  }
}
