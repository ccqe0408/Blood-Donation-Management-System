import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../config/formats.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/list_controls.dart';
import '../../../shared/offline.dart';
import '../../../shared/stream_view.dart';
import '../utils/appeal_filter.dart';

/// Appeals raised from the web console. The active ones stand under their
/// blood bank: whoever works there scans a donor for any of them at once.
class AppealListScreen extends StatefulWidget {
  const AppealListScreen({super.key});
  @override
  State<AppealListScreen> createState() => _AppealListScreenState();
}

class _AppealListScreenState extends State<AppealListScreen> {
  String _tab = 'active';
  final _search = TextEditingController();
  final _chosen = <String, String>{};

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _filter(String key, String? value) async =>
      setState(() => value == null ? _chosen.remove(key) : _chosen[key] = value);

  void _clear() {
    _search.clear();
    setState(_chosen.clear);
  }

  @override
  Widget build(BuildContext context) {
    return StreamView<List<AppealModel>>(
      stream: () => context.read<AppealRepository>().appealsStream(),
      builder: (context, all) {
        final now = DateTime.now();
        final numbers = sequenceNumbers(all.map((a) => (id: a.id, createdAt: a.createdAt)), 'APL');
        final active = AppealModel.countActive(all, now);
        final searching = _search.text.trim().isNotEmpty;
        final appeals = all.where((a) =>
            (searching || _tab == 'all' || a.isOpen(now) == (_tab == 'active')) &&
            appealMatches(a, number: numbers[a.id] ?? '', now: now, query: _search.text, chosen: _chosen)).toList();
        Widget card(AppealModel a) => Padding(
              padding: const EdgeInsets.only(bottom: 14), child: _AppealCard(appeal: a, number: numbers[a.id] ?? '', status: a.displayStatus(now)));
        return Column(children: [
          ListControls(
            tabs: [('active', 'Active', active), ('ended', 'Ended', all.length - active), ('all', 'All', all.length)],
            tab: _tab,
            onTab: (v) => setState(() => _tab = v),
            search: _search,
            hint: 'Blood bank, number or blood type',
            what: 'appeals',
            groups: appealFilterGroups(all),
            chosen: _chosen,
            onFilter: _filter,
          ),
          Expanded(child: appeals.isEmpty
              ? NothingFound(
                  narrowed: searching || _chosen.isNotEmpty,
                  empty: _tab == 'active' ? 'No active appeals. New appeals are raised from the web console.' : 'No appeals.',
                  onClear: _clear,
                )
              : ListView(padding: const EdgeInsets.fromLTRB(18, 4, 18, 24), children: [
                  if (_tab == 'active' && !searching)
                    for (final group in AppealModel.byHospital(appeals)) ...[
                      _BankHeader(group.hospital),
                      for (final a in group.appeals) card(a),
                      const SizedBox(height: 6),
                    ]
                  else
                    for (final a in appeals) card(a),
                ])),
        ]);
      },
    );
  }
}

class _BankHeader extends StatelessWidget {
  final String hospital;
  const _BankHeader(this.hospital);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(children: [
          Expanded(child: Text(hospital, style: Theme.of(context).textTheme.titleMedium)),
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: OfflineScope.of(context)
                ? null
                : () => context.push(Uri(path: '/appeals/scan', queryParameters: {'hospital': hospital}).toString()),
            icon: const Icon(Icons.qr_code_scanner, size: 18),
            label: const Text('Scan donor'),
          ),
        ]),
      );
}

class _AppealCard extends StatelessWidget {
  final AppealModel appeal;
  final String number;
  final String status;
  const _AppealCard({required this.appeal, required this.number, required this.status});

  @override
  Widget build(BuildContext context) {
    final progress = appeal.unitsNeeded > 0 ? (appeal.unitsCollected / appeal.unitsNeeded).clamp(0.0, 1.0) : 0.0;
    return CPlusCard(
      onTap: () => context.push('/appeals/${appeal.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          BloodTypeTag(appeal.bloodType, urgent: appeal.urgency == 'critical'),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${appeal.typeLabel} · $number', style: Theme.of(context).textTheme.bodySmall),
            Text(appeal.hospital, style: Theme.of(context).textTheme.titleMedium),
            Text('Until ${AppFormats.dateTime.format(appeal.expiredAt)}', style: Theme.of(context).textTheme.bodySmall),
          ])),
          if (appeal.urgency != 'normal')
            StatusChip(label: appeal.urgencyLabel, tone: appeal.urgency == 'critical' ? ChipTone.crimson : ChipTone.wait),
        ]),
        const SizedBox(height: 14),
        ThinBar(value: progress),
        const SizedBox(height: 8),
        if (status != 'active') ...[
          StatusChip(label: appealStatuses[status]!, tone: status == 'fulfilled' ? ChipTone.ok : ChipTone.muted),
          const SizedBox(height: 8),
        ],
        Text('${appeal.unitsCollected} of ${appeal.unitsNeeded} units donated', style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }
}
