import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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
import 'defer_donor_dialog.dart';
import 'donor_id_card.dart';
import 'donor_status_card.dart';
import 'on_site_view.dart';
import 'reason_dialog.dart';
import 'scan_donor_page.dart';

typedef _Found = ({DonorStatus status, CheckInModel? checkIn, bool booked, List<EventModel> elsewhere});

/// A donor scanned at an event: how far they have come there, and the one
/// thing to do next.
class EventDonorCard extends StatefulWidget {
  final String eventId;
  final UserModel donor;
  const EventDonorCard({super.key, required this.eventId, required this.donor});

  @override
  State<EventDonorCard> createState() => _EventDonorCardState();
}

class _EventDonorCardState extends State<EventDonorCard> {
  _Found? _found;
  Object? _error;
  /// Why the last tap was not saved, shown on the card: a message at the foot
  /// of the page would be behind it.
  String? _notSaved;
  bool _busy = false;

  UserModel get _donor => widget.donor;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final onSite = context.read<OnSiteRepository>();
    final events = context.read<EventRepository>();
    try {
      final (status, checkIn, booking, elsewhere) = await (
        onSite.statusOf(_donor, on: DateTime.now()),
        onSite.getCheckIn(widget.eventId, _donor.id),
        events.getBooking(widget.eventId, _donor.id),
        events.bookedElsewhereToday(_donor.id, thanEventId: widget.eventId),
      ).wait;
      if (!mounted) return;
      setState(() => _found = (status: status, checkIn: checkIn, booked: booking?.status == 'booked', elsewhere: elsewhere));
      // Felt without looking: a short tap for yes, a long buzz for no.
      status.canDonate ? HapticFeedback.mediumImpact() : HapticFeedback.vibrate();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _close(ScanChoice choice) => Navigator.pop(context, choice);

  Future<void> _checkIn({String? overrideReason}) async {
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() { _busy = true; _notSaved = null; });
    try {
      await context.read<OnSiteRepository>()
          .checkIn(eventId: widget.eventId, userId: _donor.id, adminId: auth.userId, overrideReason: overrideReason);
      HapticFeedback.mediumImpact();
      messenger.showSnackBar(SnackBar(content: Text('${_donor.fullName} checked in'), duration: const Duration(seconds: 2)));
      if (mounted) _close(const ScanNext());
    } catch (e) {
      if (mounted) setState(() { _busy = false; _notSaved = 'Not checked in. ${friendlyError(e)}'; });
    }
  }

  Future<void> _checkInAnyway(String problem) async {
    final reason = await showReasonDialog(
      context,
      title: 'Check in anyway?',
      message: problem,
      confirmLabel: 'Check in',
      suggestions: const ['The medical officer will decide', 'Donor showed proof'],
    );
    if (reason != null && mounted) await _checkIn(overrideReason: reason);
  }

  Future<void> _defer() async {
    setState(() => _busy = true);
    final done = await deferDonor(context, donor: _donor, eventId: widget.eventId);
    if (!mounted) return;
    setState(() => _busy = false);
    if (done) _close(const ScanNext());
  }

  @override
  Widget build(BuildContext context) {
    final found = _found;
    if (_error != null) {
      return LoadError(error: _error!, onRetry: () { setState(() => _error = null); _load(); });
    }
    if (found == null) return CheckingDonor(_donor);
    final (:status, :checkIn, :booked, :elsewhere) = found;
    final donation = status.entries.donations.where((d) => d.eventId == widget.eventId && d.status != 'cancelled').firstOrNull;
    final deferral = status.entries.deferrals.where((d) => d.eventId == widget.eventId && d.status == 'active').firstOrNull;
    final step = DonorStep.of(
      switchedOff: status.switchedOff, donated: donation != null, deferred: deferral != null,
      checkedIn: checkIn != null, canDonate: status.canDonate,
    );
    final offline = OfflineScope.of(context);
    final can = !_busy && !offline;
    const gap = SizedBox(height: 12);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      switch (step) {
        DonorStep.donated => const AnswerCard(ok: true, title: 'Already recorded', text: 'This donor has given blood at this event.'),
        DonorStep.deferred => AnswerCard(
            ok: false,
            title: 'Deferred here',
            text: '${deferral!.reasonLabel} · ${deferral.permanent ? 'for good' : 'until ${AppFormats.date.format(deferral.deferredUntil!)}'}'
                '${deferral.notes == null ? '' : '\n${deferral.notes}'}',
          ),
        _ => DonorStatusCard(status),
      },
      gap,
      if (elsewhere.isNotEmpty && !booked) ...[
        CPlusCard(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const StatusChip(label: 'Booked at another event today', tone: ChipTone.wait),
            const SizedBox(height: 6),
            for (final e in elsewhere)
              Text('${e.name} · ${AppFormats.time.format(e.startTime)} · ${e.locationName}', style: const TextStyle(color: AppTheme.ink)),
          ]),
        ),
        gap,
      ],
      DonorIdCard(_donor, chips: [
        StatusChip(label: booked ? 'Booked' : 'Walk-in', tone: booked ? ChipTone.ok : ChipTone.muted),
        if (step == DonorStep.waiting)
          StatusChip(label: 'Waiting ${waitedText(DateTime.now().difference(checkIn!.checkedInAt))}', tone: ChipTone.info),
      ]),
      const SizedBox(height: 16),
      if (_notSaved != null)
        Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(_notSaved!, style: const TextStyle(color: AppTheme.crimson))),
      ...switch (step) {
        DonorStep.arrived => [
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.ok),
              onPressed: can ? _checkIn : null, icon: const Icon(Icons.how_to_reg), label: const Text('Check in'),
            ),
            NextDonorButton(busy: _busy),
          ],
        DonorStep.refused => [
            NextDonorButton(busy: _busy, main: true),
            TextButton(onPressed: can ? () => _checkInAnyway(status.problem!) : null, child: const Text('Check in anyway')),
          ],
        DonorStep.waiting => [
            ElevatedButton.icon(
              onPressed: can ? () => _close(ScanOpen('/events/${widget.eventId}/record', extra: _donor.id)) : null,
              icon: const Icon(Icons.bloodtype_outlined), label: const Text('Record donation'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: can ? _defer : null, child: const Text('Defer')),
            NextDonorButton(busy: _busy),
          ],
        DonorStep.donated => [
            ElevatedButton(onPressed: () => _close(ScanOpen('/donations/${donation!.id}')), child: const Text('View record')),
            NextDonorButton(busy: _busy),
          ],
        DonorStep.deferred || DonorStep.switchedOff => [NextDonorButton(busy: _busy, main: true)],
      },
      if (offline) const PaperNotice(),
    ]);
  }
}

/// While a scanned donor is looked up.
class CheckingDonor extends StatelessWidget {
  final UserModel donor;
  const CheckingDonor(this.donor, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 12),
          Text('Checking ${donor.fullName}', textAlign: TextAlign.center),
        ]),
      );
}

/// Closes the card and goes on with the camera. [main] where there is nothing
/// else to do for this donor.
class NextDonorButton extends StatelessWidget {
  final bool busy;
  final bool main;
  const NextDonorButton({super.key, required this.busy, this.main = false});

  @override
  Widget build(BuildContext context) {
    final go = busy ? null : () => Navigator.pop<ScanChoice>(context, const ScanNext());
    const icon = Icon(Icons.qr_code_scanner);
    const label = Text('Scan next donor');
    return main ? ElevatedButton.icon(onPressed: go, icon: icon, label: label) : TextButton.icon(onPressed: go, icon: icon, label: label);
  }
}
