import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/constants.dart';
import '../../../config/formats.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/offline.dart';
import '../../../shared/stream_view.dart';
import '../../events/widgets/defer_donor_dialog.dart';
import '../../events/widgets/donor_id_card.dart';
import '../../events/widgets/donor_status_card.dart';
import '../../events/widgets/event_donor_card.dart';
import '../../events/widgets/scan_donor_page.dart';

typedef _Found = ({DonorStatus status, List<AppealModel> appeals, Map<String, String> numbers, Set<String> pledged});

/// A donor scanned at a blood bank: whether they may give blood, then which of
/// the bank's appeals the donation counts towards.
class AppealDonorCard extends StatefulWidget {
  final String hospital;
  /// The appeal staff scanned from, suggested first.
  final String? appealId;
  final UserModel donor;
  const AppealDonorCard({super.key, required this.hospital, this.appealId, required this.donor});

  @override
  State<AppealDonorCard> createState() => _AppealDonorCardState();
}

class _AppealDonorCardState extends State<AppealDonorCard> {
  _Found? _found;
  Object? _error;
  /// Asked for when the donor's profile does not say.
  late String _bloodType = widget.donor.bloodType;
  /// What staff picked instead of the suggestion.
  String? _pickedId;
  bool _busy = false;

  UserModel get _donor => widget.donor;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = context.read<AppealRepository>();
    final onSite = context.read<OnSiteRepository>();
    try {
      final (status, all) = await (onSite.statusOf(_donor, on: DateTime.now()), repo.allAppeals()).wait;
      final now = DateTime.now();
      final here = all.where((a) => AppealModel.placeKey(a.hospital) == AppealModel.placeKey(widget.hospital) && a.isOpen(now)).toList();
      final pledged = await repo.pledgedAmong(here.map((a) => a.id), _donor.id);
      if (!mounted) return;
      setState(() => _found = (
            status: status, appeals: here, pledged: pledged,
            numbers: sequenceNumbers(all.map((a) => (id: a.id, createdAt: a.createdAt)), 'APL'),
          ));
      status.canDonate ? HapticFeedback.mediumImpact() : HapticFeedback.vibrate();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _defer(String appealId) async {
    setState(() => _busy = true);
    final done = await deferDonor(context, donor: _donor, appealId: appealId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) Navigator.pop<ScanChoice>(context, const ScanNext());
  }

  @override
  Widget build(BuildContext context) {
    final found = _found;
    if (_error != null) {
      return LoadError(error: _error!, onRetry: () { setState(() => _error = null); _load(); });
    }
    if (found == null) return CheckingDonor(_donor);
    final status = found.status;
    final now = DateTime.now();
    // One donation counts towards one appeal.
    final recorded = status.entries.donations
        .where((d) => d.appealId != null && d.status != 'cancelled' && DateUtils.isSameDay(d.donationDate, now))
        .firstOrNull;
    const gap = SizedBox(height: 12);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      recorded != null
          ? AnswerCard(ok: true, title: 'Already recorded', text: 'This donor gave blood today at ${recorded.eventName}.')
          : DonorStatusCard(status),
      gap,
      DonorIdCard(_donor),
      const SizedBox(height: 16),
      if (recorded != null) ...[
        ElevatedButton(
          onPressed: () => Navigator.pop<ScanChoice>(context, ScanOpen('/donations/${recorded.id}')), child: const Text('View record')),
        NextDonorButton(busy: _busy),
      ] else if (status.switchedOff)
        NextDonorButton(busy: _busy, main: true)
      else
        ..._choose(found),
    ]);
  }

  List<Widget> _choose(_Found found) {
    final (:options, :suggested) = AppealModel.optionsFor(
      found.appeals, hospital: widget.hospital, bloodType: _bloodType, now: DateTime.now(),
      pledgedIds: found.pledged, preferredId: widget.appealId,
    );
    final chosen = options.where((a) => a.id == _pickedId).firstOrNull ?? suggested;
    final offline = OfflineScope.of(context);
    final can = !_busy && !offline;
    final canDonate = found.status.canDonate;
    void record() => Navigator.pop<ScanChoice>(
        context, ScanOpen('/appeals/${chosen!.id}/record', extra: {'userId': _donor.id, 'bloodType': _bloodType}));
    return [
      if (_donor.bloodType.isEmpty) ...[
        const SectionHeader("What is the donor's blood type?"),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final t in AppConstants.bloodTypes)
            ChoiceChip(
              label: Text(displayBloodType(t), style: TextStyle(color: _bloodType == t ? Colors.white : AppTheme.inkSecondary)),
              selected: _bloodType == t,
              onSelected: (_) => setState(() { _bloodType = t; _pickedId = null; }),
            ),
        ]),
        const SizedBox(height: 16),
      ],
      if (_bloodType.isNotEmpty && chosen == null) ...[
        CPlusCard(child: Text(
          'No appeal here needs ${displayBloodType(_bloodType)} blood, so this donation cannot be recorded for an appeal. '
          'The donor can still give at an event.',
        )),
        const SizedBox(height: 12),
      ],
      if (_bloodType.isNotEmpty && chosen != null) ...[
        SectionHeader(options.length == 1 ? 'Counts towards' : 'Which appeal does it count towards?'),
        CPlusCard(padding: const EdgeInsets.symmetric(vertical: 4), child: Column(children: [
          for (final (i, a) in options.indexed) ...[
            if (i > 0) const Divider(indent: 18, endIndent: 18),
            ListTile(
              leading: BloodTypeTag(a.bloodType, urgent: a.urgency == 'critical'),
              title: Text('${a.urgencyLabel} · ${found.numbers[a.id] ?? ''}'),
              subtitle: Text([
                '${a.unitsCollected} of ${a.unitsNeeded} units · until ${AppFormats.date.format(a.expiredAt)}',
                if (found.pledged.contains(a.id)) 'The donor pledged to this one' else if (a.id == suggested?.id && options.length > 1) 'Suggested',
              ].join('\n')),
              trailing: Icon(a.id == chosen.id ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: a.id == chosen.id ? AppTheme.brand : AppTheme.muted),
              onTap: () => setState(() => _pickedId = a.id),
            ),
          ],
        ])),
        const SizedBox(height: 16),
        if (canDonate) ...[
          ElevatedButton.icon(onPressed: can ? record : null, icon: const Icon(Icons.bloodtype_outlined), label: const Text('Record donation')),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: can ? () => _defer(chosen.id) : null, child: const Text('Defer')),
          NextDonorButton(busy: _busy),
        ] else ...[
          NextDonorButton(busy: _busy, main: true),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: can ? () => _defer(chosen.id) : null, child: const Text('Defer')),
          // The form asks why before it saves.
          TextButton(onPressed: can ? record : null, child: const Text('Record anyway')),
        ],
        if (offline) const PaperNotice(),
      ] else
        NextDonorButton(busy: _busy, main: true),
    ];
  }
}
