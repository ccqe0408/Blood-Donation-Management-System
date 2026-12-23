import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../config/formats.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import '../../../shared/offline.dart';
import '../../../shared/stream_view.dart';
import '../../events/widgets/donation_tile.dart';
import '../../events/widgets/scan_donor_page.dart';
import '../widgets/appeal_donor_card.dart';
import '../widgets/appeal_number.dart';

class AppealDetailScreen extends StatelessWidget {
  final String appealId;
  const AppealDetailScreen({super.key, required this.appealId});

  @override
  Widget build(BuildContext context) {
    final repo = context.read<AppealRepository>();
    final dateFormat = AppFormats.dateTime;
    return Scaffold(
      appBar: AppBar(title: const Text('Appeal')),
      body: StreamView<AppealModel?>(
        stream: () => repo.appealStream(appealId),
        builder: (context, appeal) {
          if (appeal == null) return const Center(child: Text('This appeal no longer exists.'));
          final status = appeal.displayStatus(DateTime.now());
          final progress = appeal.unitsNeeded > 0 ? (appeal.unitsCollected / appeal.unitsNeeded).clamp(0.0, 1.0) : 0.0;
          String cap(String s) => s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
          final urgencyTone = switch (appeal.urgency) {
            'critical' => ChipTone.crimson,
            'high' => ChipTone.wait,
            _ => ChipTone.muted,
          };
          final statusTone = switch (status) {
            'active' => ChipTone.ok,
            'fulfilled' => ChipTone.ok,
            _ => ChipTone.muted,
          };
          const muted = TextStyle(fontSize: 14, color: AppTheme.nightMuted, height: 1.35);

          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            // The need at a glance: which blood, where, by when, how far along.
            HeroCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  BloodTypeTag(appeal.bloodType, urgent: true, onNight: true, height: 34),
                  const Spacer(),
                  StatusChip(label: appeal.urgencyLabel, tone: urgencyTone, onNight: true),
                  const SizedBox(width: 6),
                  StatusChip(label: cap(status), tone: statusTone, onNight: true),
                ]),
                const SizedBox(height: 16),
                AppealNumber(appeal: appeal),
                const SizedBox(height: 4),
                Text(appeal.hospital,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w500, height: 1.25, letterSpacing: -0.4, color: Colors.white)),
                const SizedBox(height: 4),
                Text('Needed by ${dateFormat.format(appeal.expiredAt)}', style: muted),
                const SizedBox(height: 18),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(value: progress, minHeight: 4, color: AppTheme.nightRose, backgroundColor: AppTheme.nightHairline),
                ),
                const SizedBox(height: 8),
                Text('${appeal.unitsCollected} of ${appeal.unitsNeeded} units donated',
                    style: const TextStyle(fontSize: 14, color: Colors.white, fontFeatures: [FontFeature.tabularFigures()])),
                if (appeal.hospitalAddress.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  const HeroDivider(),
                  const SizedBox(height: 14),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Padding(padding: EdgeInsets.only(top: 1), child: Icon(Icons.place_outlined, size: 18, color: AppTheme.nightMuted)),
                    const SizedBox(width: 8),
                    Expanded(child: Text(appeal.hospitalAddress, style: muted)),
                  ]),
                ],
              ]),
            ),
            if (status == 'active') ...[
              const SizedBox(height: 16),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.emergency, foregroundColor: Colors.white),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scan donor'),
                onPressed: OfflineScope.of(context) ? null : () => context.push('/appeals/${appeal.id}/scan'),
              ),
            ],
            const SizedBox(height: 20),
            const SectionHeader('Donors who can give'),
            CPlusCard(
              child: Wrap(spacing: 8, runSpacing: 8, children: [for (final t in appeal.compatibleBloodTypes) BloodTypeTag(t)]),
            ),
            if (appeal.description != null && appeal.description!.isNotEmpty) ...[
              const SizedBox(height: 20),
              const SectionHeader('Notes for donors'),
              CPlusCard(child: Text(appeal.description!, style: Theme.of(context).textTheme.bodyMedium)),
            ],
            const SizedBox(height: 20),
            StreamView<List<DonationRecordModel>>(
              stream: () => context.read<DonationRepository>().appealDonationsStream(appealId),
              builder: (context, donations) {
                final donated = donations.where((d) => d.status != 'cancelled').map((d) => d.userId).toSet();
                return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  StreamView<List<Map<String, dynamic>>>(
                    stream: () => repo.pledgesStream(appealId),
                    builder: (context, pledges) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      SectionHeader('Donors who pledged (${pledges.length})'),
                      CPlusCard(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          if (pledges.isEmpty)
                            const Text('No donors have pledged yet.', style: TextStyle(color: AppTheme.textSecondary)),
                          if (pledges.isNotEmpty && status == 'active')
                            const Text('Tap a donor who has arrived to record their donation.',
                                style: TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                          for (final p in pledges)
                            _PledgeTile(
                              key: ValueKey(p['userId']),
                              pledge: p,
                              donated: donated.contains(p['userId']),
                              onRecord: status == 'active'
                                  ? () => context.push('/appeals/$appealId/record', extra: {'userId': p['userId'] as String? ?? '', 'bloodType': p['bloodType'] as String? ?? ''})
                                  : null,
                            ),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 20),
                  // Pledged or not: a wrong one is opened from here to be
                  // corrected or cancelled.
                  SectionHeader('Donations recorded (${donated.length})'),
                  CPlusCard(
                    padding: EdgeInsets.symmetric(vertical: donations.isEmpty ? 20 : 4, horizontal: donations.isEmpty ? 20 : 0),
                    child: donations.isEmpty
                        ? const Text('No donations recorded yet.', style: TextStyle(color: AppTheme.textSecondary))
                        : Column(children: [
                            for (var i = 0; i < donations.length; i++) ...[
                              if (i > 0) const Divider(indent: 18, endIndent: 18),
                              DonationTile(key: ValueKey(donations[i].id), donation: donations[i], showPlace: false, forAppeal: true),
                            ],
                          ]),
                  ),
                ]);
              },
            ),
          ]);
        },
      ),
    );
  }
}

/// A donor who pledged: when they plan to come, whether they have donated or
/// are late, a button to phone them, and a tap to record their donation.
class _PledgeTile extends StatelessWidget {
  final Map<String, dynamic> pledge;
  final bool donated;
  final VoidCallback? onRecord;
  const _PledgeTile({super.key, required this.pledge, required this.donated, this.onRecord});

  @override
  Widget build(BuildContext context) {
    final planned = (pledge['plannedDate'] as Timestamp?)?.toDate();
    final today = DateUtils.dateOnly(DateTime.now());
    final late = !donated && planned != null && DateUtils.dateOnly(planned).isBefore(today);
    final userId = pledge['userId'] as String? ?? '';
    return FutureBuilder<UserModel?>(
      future: userId.isEmpty ? Future.value(null) : context.read<UserRepository>().listedUser(userId),
      builder: (context, snap) {
        final mobile = snap.data?.mobile ?? '';
        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('${pledge['fullName'] ?? 'Donor'} · ${pledge['bloodType'] ?? ''}'),
          subtitle: planned == null
              ? null
              : Text(
                  late ? 'Planned ${AppFormats.weekdayDate.format(planned)} · not come yet' : 'Plans to come ${AppFormats.weekdayDate.format(planned)}',
                  style: late ? const TextStyle(color: AppTheme.error) : null,
                ),
          onTap: donated || userId.isEmpty ? null : onRecord,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (donated) const StatusChip(label: 'Donated', tone: ChipTone.ok),
            if (!donated && mobile.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.phone),
                tooltip: 'Call $mobile',
                onPressed: () => launchUrl(Uri.parse('tel:$mobile')),
              ),
          ]),
        );
      },
    );
  }
}

/// Scanning at a blood bank. From an appeal, [appealId], that one is suggested
/// first; from the bank's heading, whichever suits the donor.
class AppealScanScreen extends StatelessWidget {
  final String? appealId;
  final String? hospital;
  const AppealScanScreen({super.key, this.appealId, this.hospital});

  Widget _page(String hospital) => ScanDonorPage(
        place: hospital,
        card: (donor) => AppealDonorCard(hospital: hospital, appealId: appealId, donor: donor),
      );

  @override
  Widget build(BuildContext context) => appealId == null
      ? _page(hospital ?? '')
      : StreamView<AppealModel?>(
          stream: () => context.read<AppealRepository>().appealStream(appealId!),
          placeholder: (child) => Scaffold(appBar: AppBar(title: const Text('Scan donor')), body: child),
          builder: (context, appeal) => appeal == null
              ? Scaffold(appBar: AppBar(title: const Text('Scan donor')), body: const Center(child: Text('This appeal no longer exists.')))
              : _page(appeal.hospital),
        );
}
