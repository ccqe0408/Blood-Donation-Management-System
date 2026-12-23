import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../../config/errors.dart';
import '../../../config/formats.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/offline.dart';
import '../../../shared/stream_view.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';
import '../widgets/masked_id.dart';
import '../widgets/reason_dialog.dart';
import '../widgets/record_history_card.dart';

class DonationDetailScreen extends StatelessWidget {
  final String donationId;
  const DonationDetailScreen({super.key, required this.donationId});

  Future<void> _cancel(BuildContext context, DonationRecordModel donation) async {
    final reason = await showReasonDialog(
      context,
      title: 'Cancel this donation record?',
      message: 'Only for a record entered by mistake. It stops counting in totals and towards any appeal, and the donor is told. This cannot be undone.',
      confirmLabel: 'Cancel record',
      suggestions: const ['Wrong donor selected', 'Entered twice', 'Donation did not go ahead'],
      destructive: true,
    );
    if (reason == null || !context.mounted) return;
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await context.read<DonationRepository>().cancelDonationRecord(donation, reason: reason, adminId: auth.userId);
      messenger.showSnackBar(const SnackBar(content: Text('Donation record cancelled')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Not cancelled. ${friendlyError(e)}'), backgroundColor: AppTheme.error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamView<DonationRecordModel?>(
      stream: () => context.read<DonationRepository>().donationStream(donationId),
      placeholder: (child) => Scaffold(appBar: AppBar(title: const Text('Donation')), body: child),
      builder: (context, d) {
        if (d == null) {
          return Scaffold(appBar: AppBar(title: const Text('Donation')), body: const Center(child: Text('This record no longer exists.')));
        }
        final cancelled = d.status == 'cancelled';
        final auth = context.watch<AuthBloc>().state;
        final mayChange = auth is AuthAuthenticated && auth.canChange(d.recordedBy);
        final offline = OfflineScope.of(context);
        return Scaffold(
          appBar: AppBar(title: const Text('Donation')),
          body: ListView(padding: const EdgeInsets.all(16), children: [
            _DonorReport(recordId: d.id),
            if (cancelled)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Align(alignment: Alignment.centerLeft, child: StatusChip(label: 'Cancelled', tone: ChipTone.crimson)),
              ),
            _DonorCard(userId: d.userId, appeal: d.appealId != null),
            const SizedBox(height: 12),
            CPlusCard(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Donation', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Row(children: [
                BloodTypeTag(d.bloodType.isEmpty ? '?' : d.bloodType, height: 34),
                const SizedBox(width: 12),
                Text('${d.volumeMl} ml', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              ]),
              const SizedBox(height: 12),
              _InfoRow('Type', d.donationType == 'component' ? 'Component' : 'Whole blood'),
              _InfoRow('Date', AppFormats.dateTime.format(d.donationDate)),
              _InfoRow(d.appealId != null ? 'For the appeal at' : 'Event', d.eventName),
              _InfoRow('Location', d.location),
              _InfoRow('Bag No', d.bagNo),
              _InfoRow('Weight', d.weightKg == null ? null : '${PreDonationCheck.show(d.weightKg!)} kg'),
              _InfoRow('Haemoglobin', d.haemoglobin == null ? null : '${PreDonationCheck.show(d.haemoglobin!)} g/dL'),
              _InfoRow('Blood pressure', d.bpSystolic == null || d.bpDiastolic == null ? null : '${d.bpSystolic}/${d.bpDiastolic} mmHg'),
              _InfoRow('Next eligible', d.nextEligibleDate == null ? null : AppFormats.date.format(d.nextEligibleDate!)),
              _InfoRow('Notes', d.notes),
              if (cancelled) _InfoRow('Cancelled because', d.cancelReason),
            ])),
            if (!d.countsTowardAppeal) ...[
              const SizedBox(height: 12),
              _Notice(
                chip: const StatusChip(label: 'Does not count towards the appeal', tone: ChipTone.crimson),
                text: d.appealExclusion ?? 'The lab found a blood type the appeal cannot use.',
              ),
            ],
            if (d.eligibilityIssue != null) ...[
              const SizedBox(height: 12),
              _Notice(
                chip: const StatusChip(label: 'Recorded despite a warning', tone: ChipTone.wait),
                text: '${d.eligibilityIssue}${d.overrideReason == null ? '' : '\nReason given: ${d.overrideReason}'}',
              ),
            ],
            if (!cancelled) ...[
              const SizedBox(height: 16),
              if (mayChange)
                Row(children: [
                  Expanded(child: OutlinedButton.icon(
                    onPressed: offline ? null : () => context.push('/donations/${d.id}/edit'),
                    icon: const Icon(Icons.edit_outlined), label: const Text('Edit'),
                  )),
                  const SizedBox(width: 8),
                  Expanded(child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: AppTheme.crimson, padding: const EdgeInsets.symmetric(horizontal: 8)),
                    onPressed: offline ? null : () => _cancel(context, d),
                    icon: const Icon(Icons.cancel_outlined), label: const Text('Cancel record'),
                  )),
                ])
              else
                const Text('Only whoever recorded this donation, or a super admin, can change it.',
                    textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: AppTheme.muted)),
            ],
            const SizedBox(height: 12),
            RecordHistoryCard(recordId: d.id),
          ]),
        );
      },
    );
  }
}

class _DonorCard extends StatefulWidget {
  final String userId;
  final bool appeal;
  const _DonorCard({required this.userId, required this.appeal});
  @override
  State<_DonorCard> createState() => _DonorCardState();
}

class _DonorCardState extends State<_DonorCard> {
  late Future<UserModel?> _donor = context.read<UserRepository>().listedUser(widget.userId);

  @override
  Widget build(BuildContext context) {
    return CPlusCard(child: FutureBuilder<UserModel?>(
      future: _donor,
      builder: (context, snap) {
        if (snap.hasError) {
          return LoadError(error: snap.error!, onRetry: () => setState(() => _donor = context.read<UserRepository>().listedUser(widget.userId)));
        }
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        final u = snap.data;
        if (u == null) return const Text('This donor has deleted their account.');
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Donor', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          _InfoRow('Name', u.fullName),
          _InfoRow('Blood No', u.bloodNo),
          _InfoRow('Mobile', u.mobile),
          MaskedId(u),
          const SizedBox(height: 4),
          StatusChip(
            label: '${u.bloodType.isEmpty ? 'Blood type' : u.bloodType}: ${u.bloodTypeConfirmed ? 'lab confirmed' : 'self-reported'}',
            tone: u.bloodTypeConfirmed ? ChipTone.info : ChipTone.wait,
          ),
          if (widget.appeal && !u.bloodTypeConfirmed) ...[
            const SizedBox(height: 8),
            const Text('Awaiting the lab. If it finds a type the appeal cannot use, this donation stops counting towards it.',
                style: TextStyle(fontSize: 13, color: AppTheme.wait)),
          ],
          if (u.deactivated) ...[
            const SizedBox(height: 8),
            Text('Account switched off${u.deactivationReason == null ? '' : ': ${u.deactivationReason}'}',
                style: const TextStyle(color: AppTheme.crimson)),
          ],
        ]);
      },
    ));
  }
}

/// The donor says something is wrong with this record. Staff see it here;
/// the answer is given in the web console.
class _DonorReport extends StatefulWidget {
  final String recordId;
  const _DonorReport({required this.recordId});
  @override
  State<_DonorReport> createState() => _DonorReportState();
}

class _DonorReportState extends State<_DonorReport> {
  late final _report = context.read<DonationRepository>().reportStream(widget.recordId);

  @override
  Widget build(BuildContext context) => StreamBuilder<DonationReport?>(
        stream: _report,
        builder: (context, snap) {
          final report = snap.data;
          if (report == null || !report.open) return const SizedBox.shrink();
          return Padding(padding: const EdgeInsets.only(bottom: 12), child: DonorReportCard(report));
        },
      );
}

class DonorReportCard extends StatelessWidget {
  final DonationReport report;
  const DonorReportCard(this.report, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.waitSoft, borderRadius: BorderRadius.circular(AppTheme.radiusCard), border: Border.all(color: AppTheme.wait)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Donor reported a problem', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppTheme.wait)),
          const SizedBox(height: 6),
          Text(report.message, style: const TextStyle(color: AppTheme.ink)),
          const SizedBox(height: 6),
          Text('${report.statusLabel}${report.dueAt == null ? '' : ' · Reply by ${AppFormats.date.format(report.dueAt!)}'}',
              style: const TextStyle(fontSize: 13)),
          const Text('Reply in the web console.', style: TextStyle(fontSize: 13)),
        ]),
      );
}

class _Notice extends StatelessWidget {
  final Widget chip;
  final String text;
  const _Notice({required this.chip, required this.text});
  @override
  Widget build(BuildContext context) => CPlusCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [chip, const SizedBox(height: 8), Text(text)]),
      );
}

/// A label and its value; nothing at all where there is no value.
class _InfoRow extends StatelessWidget {
  final String label;
  final String? value;
  const _InfoRow(this.label, this.value);
  @override
  Widget build(BuildContext context) {
    if (value == null || value!.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 130, child: Text(label, style: const TextStyle(color: AppTheme.muted, fontSize: 14))),
        Expanded(child: Text(value!, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppTheme.ink))),
      ]),
    );
  }
}
