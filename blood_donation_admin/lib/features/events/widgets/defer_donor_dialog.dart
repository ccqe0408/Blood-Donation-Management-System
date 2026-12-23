import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/errors.dart';
import '../../../config/formats.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';

/// What staff entered when turning a donor away: the reason, any notes, and
/// until when - null for good.
typedef DeferralInput = ({String reason, String? notes, DateTime? until});

/// Asks why the donor cannot give blood today and for how long. Returns null
/// if staff back out.
/// [reason] and [notes] are filled in already when a measurement showed why.
Future<DeferralInput?> showDeferDonorDialog(BuildContext context, {required String donorName, String? reason, String? notes}) {
  return showDialog<DeferralInput>(
    context: context,
    builder: (_) => _DeferDonorDialog(donorName: donorName, reason: reason, notes: notes),
  );
}

/// Turns [donor] away for now: asks why and until when, saves it, checks them
/// in at the event and tells them when they may come back. False when staff
/// backed out or it could not be saved, which they are told.
Future<bool> deferDonor(
  BuildContext context, {
  required UserModel donor,
  String eventId = '',
  String? appealId,
  String? reason,
  String? notes,
}) async {
  final input = await showDeferDonorDialog(context, donorName: donor.fullName, reason: reason, notes: notes);
  if (input == null || !context.mounted) return false;
  final auth = context.read<AuthBloc>().state;
  if (auth is! AuthAuthenticated) return false;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await context.read<OnSiteRepository>().defer(DeferralModel(
      id: '', userId: donor.id, reason: input.reason, notes: input.notes, deferredUntil: input.until,
      eventId: eventId, appealId: appealId, recordedBy: auth.userId, createdAt: DateTime.now(),
    ));
    messenger.showSnackBar(SnackBar(content: Text('${donor.fullName} deferred')));
    return true;
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('Not deferred. ${friendlyError(e)}'), backgroundColor: AppTheme.error));
    return false;
  }
}

class _DeferDonorDialog extends StatefulWidget {
  final String donorName;
  final String? reason;
  final String? notes;
  const _DeferDonorDialog({required this.donorName, this.reason, this.notes});
  @override
  State<_DeferDonorDialog> createState() => _DeferDonorDialogState();
}

class _DeferDonorDialogState extends State<_DeferDonorDialog> {
  /// Common lengths, in days; null for good.
  static const _lengths = <(String, int?)>[
    ('1 week', 7), ('1 month', 30), ('3 months', 90), ('6 months', 180), ('1 year', 365), ('Permanent', null),
  ];

  late String? _reason = widget.reason;
  late final _notes = TextEditingController(text: widget.notes);
  int? _days = 30;
  bool _permanent = false;
  DateTime? _customUntil;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  DateTime get _today => DateUtils.dateOnly(DateTime.now());

  DateTime? get _until => _permanent ? null : _customUntil ?? _today.add(Duration(days: _days ?? 30));

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _until ?? _today.add(const Duration(days: 30)),
      firstDate: _today.add(const Duration(days: 1)),
      lastDate: _today.add(const Duration(days: 365 * 5)),
    );
    if (picked != null) setState(() { _customUntil = picked; _permanent = false; _days = null; });
  }

  @override
  Widget build(BuildContext context) {
    final dateFormat = AppFormats.date;
    return AlertDialog(
      title: Text('Defer ${widget.donorName}'),
      content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('The donor cannot give blood today. They are told when they may come back.',
            style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _reason,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Reason'),
          items: DeferralModel.reasons.entries
              .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value.$1, overflow: TextOverflow.ellipsis)))
              .toList(),
          onChanged: (v) => setState(() => _reason = v),
        ),
        const SizedBox(height: 12),
        const Text('Deferred for', style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final (label, days) in _lengths)
            ChoiceChip(
              label: Text(label),
              selected: _customUntil == null && (days == null ? _permanent : !_permanent && _days == days),
              onSelected: (_) => setState(() { _customUntil = null; _permanent = days == null; _days = days; }),
            ),
          ActionChip(avatar: const Icon(Icons.edit_calendar_outlined, size: 16), label: const Text('Pick date'), onPressed: _pickDate),
        ]),
        const SizedBox(height: 8),
        Text(_until == null ? 'Deferred for good' : 'May donate again from ${dateFormat.format(_until!)}',
            style: TextStyle(fontWeight: FontWeight.w600, color: _permanent ? AppTheme.error : AppTheme.textPrimary)),
        const SizedBox(height: 12),
        TextField(controller: _notes, maxLines: 2, decoration: const InputDecoration(labelText: 'Notes (optional)', hintText: 'e.g. Hb 11.8 g/dL')),
      ])),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _reason == null
              ? null
              : () => Navigator.pop(context, (
                    reason: _reason!,
                    notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
                    until: _until,
                  )),
          child: const Text('Defer donor'),
        ),
      ],
    );
  }
}
