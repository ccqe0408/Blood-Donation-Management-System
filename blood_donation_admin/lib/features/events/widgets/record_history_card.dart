import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/formats.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/stream_view.dart';

/// Who recorded, edited and cancelled a donation record, when and why,
/// newest first.
class RecordHistoryCard extends StatelessWidget {
  final String recordId;
  const RecordHistoryCard({super.key, required this.recordId});

  @override
  Widget build(BuildContext context) {
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: StreamView<List<RecordChange>>(
      stream: () => context.read<DonationRepository>().historyStream(recordId),
      builder: (context, entries) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('History', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
        if (entries.isEmpty)
          const Text('No history kept for this record. It was entered before changes were tracked.',
              style: TextStyle(color: AppTheme.textSecondary)),
        for (final e in entries) _Entry(entry: e),
      ]),
    )));
  }
}

class _Entry extends StatelessWidget {
  final RecordChange entry;
  const _Entry({required this.entry});

  @override
  Widget build(BuildContext context) {
    final color = switch (entry.action) {
      'cancelled' => AppTheme.error,
      'edited' => AppTheme.wait,
      _ => AppTheme.ok,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(switch (entry.action) { 'cancelled' => Icons.cancel_outlined, 'edited' => Icons.edit_outlined, _ => Icons.add_circle_outline },
            size: 18, color: color),
        const SizedBox(width: 8),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          FutureBuilder<String>(
            future: context.read<AdminRepository>().nameOf(entry.by),
            builder: (context, name) => Text(
              '${entry.actionLabel} by ${name.data ?? '…'}',
              style: TextStyle(fontWeight: FontWeight.w600, color: color),
            ),
          ),
          Text(AppFormats.dateTime.format(entry.at), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          if (entry.changes.isNotEmpty) Text(entry.changeSummary),
          if (entry.reason != null) Text('Reason: ${entry.reason}', style: const TextStyle(fontStyle: FontStyle.italic)),
        ])),
      ]),
    );
  }
}
