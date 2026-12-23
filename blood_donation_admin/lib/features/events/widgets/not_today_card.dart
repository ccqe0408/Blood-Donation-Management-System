import 'package:flutter/material.dart';
import '../../../config/formats.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../shared/cplus.dart';

/// In place of the on-site buttons before the event's day: greyed, saying
/// what will be here and when, so staff do not look for it.
class NotTodayCard extends StatelessWidget {
  final EventModel event;
  const NotTodayCard({super.key, required this.event});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: 0.65,
      child: CPlusCard(child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.lock_clock_outlined, color: AppTheme.muted),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('On site', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 2),
          Text('Scanning donors opens on the day, ${AppFormats.weekdayDate.format(event.startTime)}.'),
        ])),
      ])),
    );
  }
}
