import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../config/theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/cplus.dart';
import '../../../shared/donor_standing_scope.dart';
import '../../../shared/failure.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_state.dart';

String _donationType(AppLocalizations l10n, String type) => type == 'component' ? l10n.componentDonation : l10n.wholeBlood;

/// One donation: what was recorded, what has been changed since and why, and
/// the donor's own report when something in it is wrong.
class UserDonationDetailScreen extends StatelessWidget {
  final String donationId;
  const UserDonationDetailScreen({super.key, required this.donationId});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final userId = (context.read<AuthBloc>().state as AuthAuthenticated).userId;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.donationDetail)),
      body: LiveData<List<DonationRecordModel>>(
        create: () => context.read<DonationRepository>().userDonationsStream(userId),
        watch: userId,
        builder: (context, records) {
          final record = records.where((r) => r.id == donationId).firstOrNull;
          if (record == null) return Center(child: Text(l10n.donationNotFound));
          final isCancelled = record.status == 'cancelled';
          final reason = (record.cancelReason ?? '').trim();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              if (isCancelled)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: AppTheme.crimsonSoft,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.crimson.withValues(alpha: 0.3)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.cancel, color: AppTheme.crimson),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(l10n.donationCancelledTitle, style: const TextStyle(color: AppTheme.crimson, fontWeight: FontWeight.w600, fontSize: 16)),
                        const SizedBox(height: 2),
                        Text(reason.isEmpty ? l10n.donationCancelledByAdmin : '${l10n.donationCancelledByAdmin}\n${l10n.reasonLine(reason)}',
                            style: const TextStyle(color: AppTheme.crimson, fontSize: 13)),
                      ]),
                    ),
                  ]),
                ),
              Center(child: Opacity(opacity: isCancelled ? 0.45 : 1, child: BloodTypeTag(record.bloodType, height: 34))),
              const SizedBox(height: 12),
              Center(child: Text('${record.volumeMl} ml', style: TextStyle(
                fontSize: 40, fontWeight: FontWeight.w300, letterSpacing: -1.6, height: 1,
                color: isCancelled ? AppTheme.muted : AppTheme.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ))),
              const SizedBox(height: 24),
              SectionHeader(l10n.donationInformation),
              CPlusCard(
                child: Column(children: [
                  _InfoRow(icon: Icons.medical_services_outlined, label: l10n.donationTypeLabel, value: _donationType(l10n, record.donationType)),
                  _InfoRow(icon: Icons.water_drop_outlined, label: l10n.volume, value: '${record.volumeMl} ml'),
                  _InfoRow(icon: Icons.calendar_today, label: l10n.donationDate, value: DateFormat('d MMM yyyy, h:mm a', locale).format(record.donationDate)),
                  if (record.nextEligibleDate != null && !isCancelled)
                    _InfoRow(icon: Icons.event_available, label: l10n.nextEligibleDate, value: DateFormat('d MMM yyyy', locale).format(record.nextEligibleDate!)),
                ]),
              ),
              // A cancelled record may hold someone else's numbers.
              if (!isCancelled && DonationLimits.any(record)) _Checks(record: record),
              const SizedBox(height: 24),
              // For an appeal the record names the hospital, not an event.
              SectionHeader(record.appealId == null ? l10n.eventInformation : l10n.emergencyBloodRequest),
              CPlusCard(
                onTap: record.appealId == null ? null : () => context.push('/emergency/${record.appealId}'),
                child: Column(children: [
                  if (record.appealId == null)
                    _InfoRow(icon: Icons.event, label: l10n.eventLabel, value: record.eventName)
                  else
                    Row(children: [
                      Expanded(child: _InfoRow(icon: Icons.local_hospital_outlined, label: l10n.bloodBank, value: record.eventName)),
                      const Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 22),
                    ]),
                  _InfoRow(icon: Icons.location_on_outlined, label: l10n.locationLabel, value: record.location),
                ]),
              ),
              _History(recordId: record.id),
              const SizedBox(height: 24),
              _Report(recordId: record.id, userId: userId),
            ],
          );
        },
      ),
    );
  }
}

/// What was measured before the donation, each beside the range the National
/// Blood Centre accepts. Numbers only: no verdict on them.
class _Checks extends StatelessWidget {
  final DonationRecordModel record;
  const _Checks({required this.record});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final ic = DonorStandingScope.of(context)?.user.icPassport ?? '';
    final haemoglobinRange = switch (DonationLimits.isMale(ic)) {
      true => DonationLimits.hbMen,
      false => DonationLimits.hbWomen,
      null => l10n.checkMenWomen(DonationLimits.hbMen, DonationLimits.hbWomen),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 24),
      SectionHeader(l10n.checksTitle),
      CPlusCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (record.weightKg != null)
            _InfoRow(
              icon: Icons.monitor_weight_outlined,
              label: l10n.checkWeight,
              value: '${DonationLimits.show(record.weightKg!)} kg',
              note: l10n.checkRange(l10n.checkAtLeast('${DonationLimits.minWeight(record.donationType)} kg')),
            ),
          if (record.haemoglobin != null)
            _InfoRow(
              icon: Icons.bloodtype_outlined,
              label: l10n.checkHaemoglobin,
              value: '${DonationLimits.show(record.haemoglobin!)} g/dL',
              note: l10n.checkRange(haemoglobinRange),
            ),
          if (record.bpSystolic != null && record.bpDiastolic != null)
            _InfoRow(
              icon: Icons.favorite_border_rounded,
              label: l10n.checkBloodPressure,
              value: '${record.bpSystolic}/${record.bpDiastolic} mmHg',
              note: l10n.checkRange(DonationLimits.bloodPressure),
            ),
          const SizedBox(height: 8),
          Text(l10n.checksNote, style: Theme.of(context).textTheme.bodySmall),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 40)),
              onPressed: () => context.push('/profile/help'),
              child: Text(l10n.contactBloodBank),
            ),
          ),
        ]),
      ),
    ]);
  }
}

/// When the record was made, corrected or cancelled, what changed and why.
class _History extends StatelessWidget {
  final String recordId;
  const _History({required this.recordId});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    String value(String field, Object? v) => switch (field) {
          _ when v == null || v == '' => '–',
          'volumeMl' => '$v ml',
          'donationType' => _donationType(l10n, '$v'),
          'eventName' => '$v',
          _ => displayBloodType('$v'),
        };
    String name(String field) => switch (field) {
          'volumeMl' => l10n.volume,
          'donationType' => l10n.donationTypeLabel,
          'eventName' => l10n.eventLabel,
          _ => l10n.bloodType,
        };
    return LiveData<List<RecordChange>>(
      create: () => context.read<ReportRepository>().historyStream(recordId),
      watch: recordId,
      loading: const SizedBox.shrink(),
      builder: (context, changes) {
        // Records made before changes were kept have none.
        if (changes.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.only(top: 24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SectionHeader(l10n.historyTitle),
            CPlusCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final (i, c) in changes.indexed) ...[
                  if (i > 0) const Divider(height: 24),
                  Text(
                    switch (c.action) { 'edited' => l10n.historyEdited, 'cancelled' => l10n.historyCancelled, _ => l10n.historyCreated },
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    [l10n.byStaff, if (c.at != null) DateFormat('d MMM yyyy, h:mm a', locale).format(c.at!)].join(' · '),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (c.action == 'edited')
                    for (final e in c.changes.entries)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('${name(e.key)}: ${value(e.key, e.value.from)} → ${value(e.key, e.value.to)}',
                            style: Theme.of(context).textTheme.bodyMedium),
                      ),
                  if (c.reason != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(l10n.reasonLine(c.reason!), style: Theme.of(context).textTheme.bodyMedium),
                    ),
                ],
              ]),
            ),
          ]),
        );
      },
    );
  }
}

/// "Report a problem", and once sent, how far the blood bank has got with it.
/// Only one report can be open at a time.
class _Report extends StatelessWidget {
  final String recordId;
  final String userId;
  const _Report({required this.recordId, required this.userId});

  Future<void> _write(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final reports = context.read<ReportRepository>();
    final sent = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ReportDialog(send: (text) => reports.send(recordId, userId: userId, message: text)),
    );
    if (sent == true && context.mounted) showDone(context, l10n.reportSent);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    Widget button(String label) => OutlinedButton.icon(
          onPressed: () => _write(context), icon: const Icon(Icons.rate_review_outlined, size: 18), label: Text(label),
        );
    return LiveData<DonationReport?>(
      create: () => context.read<ReportRepository>().reportStream(recordId),
      watch: recordId,
      loading: const SizedBox(height: 48),
      builder: (context, report) {
        if (report == null) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            button(l10n.reportProblem),
            const SizedBox(height: 6),
            Text(l10n.reportReplyTime, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
          ]);
        }
        final (label, tone) = switch (report.status) {
          'processing' => (l10n.reportProcessing, ChipTone.info),
          'more_time' => (l10n.reportMoreTime, ChipTone.wait),
          'resolved' => (l10n.reportResolved, ChipTone.ok),
          _ => (l10n.reportSubmitted, ChipTone.info),
        };
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionHeader(l10n.reportTitle),
          CPlusCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                StatusChip(label: label, tone: tone),
                if (!report.resolved && report.dueAt != null)
                  Text(l10n.reportDue(DateFormat('EEE, d MMM', locale).format(report.dueAt!)), style: Theme.of(context).textTheme.bodySmall),
              ]),
              if (report.status == 'submitted') ...[
                const SizedBox(height: 6),
                Text(l10n.reportReplyTime, style: Theme.of(context).textTheme.bodySmall),
              ],
              for (final step in report.log) _ReportStepRow(step: step),
            ]),
          ),
          if (report.resolved) ...[const SizedBox(height: 12), button(l10n.reportAgain)],
        ]);
      },
    );
  }
}

class _ReportStepRow extends StatelessWidget {
  final ReportStep step;
  const _ReportStepRow({required this.step});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final title = switch (step.kind) {
      'processing' => l10n.reportProcessing,
      'more_time' => l10n.reportMoreTime,
      'resolved' => step.outcome == 'corrected' ? l10n.reportCorrected : l10n.reportConfirmed,
      _ => l10n.reportSubmitted,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleSmall),
        if (step.at != null) Text(DateFormat('d MMM yyyy, h:mm a', locale).format(step.at!), style: Theme.of(context).textTheme.bodySmall),
        if (step.text.trim().isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(step.text.trim(), style: Theme.of(context).textTheme.bodyMedium)),
        if (step.kind == 'more_time' && step.dueAt != null)
          Text(l10n.reportDue(DateFormat('EEE, d MMM', locale).format(step.dueAt!)), style: Theme.of(context).textTheme.bodyMedium),
      ]),
    );
  }
}

/// One message to the blood bank. What was typed stays when sending fails.
class _ReportDialog extends StatefulWidget {
  final Future<void> Function(String text) send;
  const _ReportDialog({required this.send});
  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _text = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context)!;
    if (_text.text.trim().isEmpty) {
      setState(() => _error = l10n.required);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.send(_text.text).timeout(actionTimeout);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Report could not be sent: $e');
      if (mounted) {
        setState(() {
          _busy = false;
          _error = failureText(l10n, e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.reportProblem),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          TextField(
            controller: _text,
            enabled: !_busy,
            autofocus: true,
            minLines: 3,
            maxLines: 6,
            maxLength: DonationReport.maxLength,
            decoration: InputDecoration(labelText: l10n.reportAsk, errorText: _error, errorMaxLines: 3, alignLabelWithHint: true),
          ),
          Text(l10n.reportReplyTime, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: Text(l10n.cancel)),
        ElevatedButton(
          onPressed: _busy ? null : _send,
          child: _busy
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : Text(l10n.send),
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final String? note;
  const _InfoRow({required this.icon, required this.label, required this.value, this.note});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        Icon(icon, size: 20, color: AppTheme.textSecondary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
            const SizedBox(height: 2),
            Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
            if (note != null) Text(note!, style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }
}
