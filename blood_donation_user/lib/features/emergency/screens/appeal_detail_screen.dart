import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart' show Position;
import '../../../shared/location_helper.dart';
import 'package:intl/intl.dart';
import '../../../config/theme.dart';
import '../../../shared/appeal_hours.dart';
import '../../../shared/directions.dart';
import '../../../shared/donor_notes.dart';
import '../../../shared/donor_standing_scope.dart';
import '../../../shared/eligibility_text.dart';
import '../../../shared/failure.dart';
import '../../../shared/quick_actions.dart';
import '../../../shared/reason_note.dart';
import '../../../shared/reminder_permission.dart';
import '../../../shared/share_links.dart';
import '../../../models/models.dart';

import '../../../repositories/repositories.dart';
import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/cplus.dart';
import 'package:blood_donation_user/shared/app_map.dart';

class AppealDetailScreen extends StatefulWidget {
  final String appealId;
  const AppealDetailScreen({super.key, required this.appealId});

  @override
  State<AppealDetailScreen> createState() => _AppealDetailScreenState();
}

class _AppealDetailScreenState extends State<AppealDetailScreen> {
  Position? _userPosition;

  @override
  void initState() {
    super.initState();
    _getUserLocation();
  }

  Future<void> _getUserLocation() async {
    final position = await getCurrentPositionOrNull();
    if (position != null && mounted) setState(() => _userPosition = position);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.emergencyBloodRequest)),
      body: LiveData<AppealModel?>(
        create: () => context.read<AppealRepository>().appealStream(widget.appealId),
        watch: widget.appealId,
        builder: (context, appeal) {
          if (appeal == null) {
            return Center(child: Padding(padding: const EdgeInsets.all(32), child: Text(l10n.appealNotFound, textAlign: TextAlign.center)));
          }
          final hospitalLatLng = LatLng(appeal.hospitalLocation.latitude, appeal.hospitalLocation.longitude);
          final place = '${appeal.hospital}, ${appeal.hospitalAddress}';
          final distanceKm = kmBetween(_userPosition, appeal.hospitalLocation);
          final progress = appeal.unitsNeeded > 0 ? (appeal.unitsCollected / appeal.unitsNeeded).clamp(0.0, 1.0) : 0.0;

          // Top to bottom: what is needed (hero), the one action (pledge),
          // getting there and passing it on, then where and who can give.
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [
              HeroCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    BloodTypeTag(appeal.bloodType, onNight: true, height: 34),
                    const SizedBox(width: 12),
                    Expanded(child: Text(l10n.urgentBloodNeeded(displayBloodType(appeal.bloodType)),
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w500, letterSpacing: -0.3))),
                  ]),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    StatusChip(label: appeal.isLowInventory ? l10n.appealTypeLowInventory : l10n.appealTypeEmergency,
                        tone: ChipTone.info, onNight: true),
                    if (appeal.urgency != 'normal')
                      StatusChip(label: appeal.urgency == 'critical' ? l10n.urgencyCritical : l10n.urgencyHigh,
                          tone: appeal.urgency == 'critical' ? ChipTone.crimson : ChipTone.wait, onNight: true),
                    StatusChip(label: '${l10n.neededBy} ${DateFormat('EEE, d MMM · h:mm a', locale).format(appeal.expiredAt)}', onNight: true),
                  ]),
                  const SizedBox(height: 18),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(2),
                    child: LinearProgressIndicator(value: progress, minHeight: 4, color: AppTheme.heroAccent, backgroundColor: const Color(0x2EFFFFFF)),
                  ),
                  const SizedBox(height: 10),
                  Text(l10n.unitsProgress(appeal.unitsCollected, appeal.unitsNeeded), style: const TextStyle(color: Colors.white, fontSize: 14)),
                  if (appeal.pledgeCount > 0)
                    Text(l10n.pledgedCount(appeal.pledgeCount), style: const TextStyle(color: AppTheme.nightMuted, fontSize: 13)),
                ]),
              ),
              const SizedBox(height: 16),
              _PledgeCard(appeal: appeal),
              const SizedBox(height: 16),
              const DonorNotes(),
              const SizedBox(height: 20),
              QuickActionRow(actions: [
                QuickAction(icon: Icons.navigation_outlined, label: 'Waze', onTap: () => openExternal(context, wazeUri(appeal.hospitalLocation, place), l10n.cannotOpenMaps)),
                QuickAction(icon: Icons.directions_outlined, label: 'Google Maps', onTap: () => openExternal(context, googleMapsUri(appeal.hospitalLocation, place), l10n.cannotOpenMaps)),
                QuickAction(
                  icon: Icons.share_outlined,
                  label: l10n.shareShort,
                  onTap: () => openExternal(
                    context,
                    whatsAppUri((appeal.isUrgent ? l10n.shareAppealText : l10n.shareAppealTextNormal)(
                      appeal.hospital,
                      appeal.bloodType,
                      DateFormat('d MMM yyyy, h:mm a', locale).format(appeal.expiredAt),
                      appeal.compatibleBloodTypes.isEmpty ? appeal.bloodType : appeal.compatibleBloodTypes.join(', '),
                      googleMapsUri(appeal.hospitalLocation, place).toString(),
                      sharedLink('/emergency/${appeal.id}'),
                    )),
                    l10n.cannotOpenLink,
                  ),
                ),
              ]),
              const SizedBox(height: 24),
              SectionHeader(l10n.bloodBank),
              CPlusCard(
                padding: EdgeInsets.zero,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (appeal.hospitalLocation.latitude != 0 || appeal.hospitalLocation.longitude != 0)
                    PlaceMapPreview(
                      point: hospitalLatLng,
                      pinIcon: Icons.local_hospital,
                      onTap: () => openExternal(context, googleMapsUri(appeal.hospitalLocation, place), l10n.cannotOpenMaps),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(appeal.hospital, style: Theme.of(context).textTheme.titleMedium),
                          if (appeal.hospitalAddress.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(appeal.hospitalAddress, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted)),
                          ],
                        ]),
                      ),
                      if (distanceKm != null) ...[
                        const SizedBox(width: 12),
                        Text(kmText(distanceKm),
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.inkSecondary)),
                      ],
                    ]),
                  ),
                  Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 12), child: AppealHours(appeal)),
                ]),
              ),
              if (appeal.compatibleBloodTypes.isNotEmpty) ...[
                const SizedBox(height: 24),
                SectionHeader(l10n.compatibleDonors),
                Wrap(spacing: 8, runSpacing: 8, children: appeal.compatibleBloodTypes.map((t) => BloodTypeTag(t)).toList()),
              ],
              if (appeal.description != null && appeal.description!.isNotEmpty) ...[
                const SizedBox(height: 24),
                SectionHeader(l10n.notesForDonors),
                CPlusCard(child: Text(appeal.description!, style: Theme.of(context).textTheme.bodyLarge)),
              ],
              _AppealNumber(appeal: appeal),
            ],
          );
        },
      ),
    );
  }
}

/// The appeal's number in small print, for a donor calling or arriving at the
/// counter. Left out when it cannot be worked out.
class _AppealNumber extends StatefulWidget {
  final AppealModel appeal;
  const _AppealNumber({required this.appeal});
  @override
  State<_AppealNumber> createState() => _AppealNumberState();
}

class _AppealNumberState extends State<_AppealNumber> {
  late final Future<String?> _number = _read();

  Future<String?> _read() async {
    try {
      return await context.read<AppealRepository>().appealNumber(widget.appeal);
    } catch (e) {
      debugPrint('Appeal: its number could not be worked out: $e');
      return null;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
        future: _number,
        builder: (context, snapshot) => snapshot.data == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.only(top: 24),
                child: SelectableText(
                  AppLocalizations.of(context)!.appealNo(snapshot.data!),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppTheme.muted),
                ),
              ),
      );
}

/// Lets a donor whose blood can help pledge the day they will go to the blood
/// bank, and once pledged, change the day or withdraw.
class _PledgeCard extends StatefulWidget {
  final AppealModel appeal;
  const _PledgeCard({required this.appeal});

  @override
  State<_PledgeCard> createState() => _PledgeCardState();
}

class _PledgeCardState extends State<_PledgeCard> {
  /// Why the donor cannot pledge, with what they can do about it, or null.
  Widget? _whyNot(DonorStanding standing) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final appeal = widget.appeal;
    final now = DateTime.now();
    final bloodType = standing.user.bloodType;
    if (standing.deactivated) return ReasonNote.forReason(context, const Ineligibility(IneligibleKind.deactivated));
    if (bloodType.isEmpty) return ReasonNote.forReason(context, const Ineligibility(IneligibleKind.noBloodType));
    if (bloodType == 'Unknown') return ReasonNote(l10n.unknownBloodTypeNote);
    if (!appeal.compatibleBloodTypes.contains(bloodType)) return ReasonNote(l10n.bloodTypeIncompatible(displayBloodType(bloodType)));
    if (!standing.confirmed) {
      return ReasonNote(l10n.cannotConfirmBody, actionLabel: l10n.retry, onAction: () => DonorStandingScope.refresh(context));
    }
    if (standing.deferredForGood) return ReasonNote.forReason(context, const Ineligibility(IneligibleKind.deferredForGood));
    final from = standing.earliestDay(now);
    final days = appeal.pledgeDays(now: now, nextEligibleDate: from);
    if (days == null) return ReasonNote(l10n.recoveringPastDeadline(DateFormat('d MMM yyyy', locale).format(from ?? appeal.expiredAt)));
    final reason = standing.check(days.first);
    return reason == null ? null : ReasonNote.forReason(context, reason);
  }

  /// Asks for a day the donor may give blood, warning when an event they
  /// booked is too near it. Null when they stop.
  Future<DateTime?> _pickDay(DonorStanding standing, {DateTime? current}) async {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final bookings = context.read<BookingRepository>();
    final now = DateTime.now();
    final days = widget.appeal.pledgeDays(now: now, nextEligibleDate: standing.earliestDay(now));
    if (days == null) return null;
    final start = current != null && !current.isBefore(days.first) && !current.isAfter(days.last) ? current : days.first;
    final picked = await showDialog<DateTime>(
      context: context, builder: (_) => _DayDialog(appeal: widget.appeal, start: start, days: days),
    );
    if (picked == null || !mounted) return null;
    final booked = await bookings.otherBookedEventStarts(standing.user.id, exceptEventId: '').timeout(actionTimeout);
    if (!mounted) return null;
    final near = DonorEligibility.tooClose(picked, booked);
    if (near != null &&
        !await askToGoOn(
          context,
          title: l10n.tooCloseTitle(DonorEligibility.bookingGapDays),
          message: l10n.pledgeNearBooking(DateFormat('d MMM yyyy', locale).format(near)),
          goOn: l10n.continueAnyway,
        )) {
      return null;
    }
    return picked;
  }

  /// The newest answer on whether they may pledge: staff may have deferred the
  /// donor since the page opened. Null, with the reason now showing, when not.
  Future<DonorStanding?> _mayPledge() async {
    final standing = await DonorStandingScope.refresh(context);
    if (!mounted || standing == null || _whyNot(standing) != null) return null;
    return standing;
  }

  Future<void> _pledge() async {
    final l10n = AppLocalizations.of(context)!;
    final repo = context.read<AppealRepository>();
    final standing = await _mayPledge();
    if (standing == null || !mounted) return;
    final user = standing.user;
    if (!await confirmPapers(context, DonorEligibility.papersFor(dateOfBirth: user.dateOfBirth, on: DateTime.now())) || !mounted) return;
    final day = await _pickDay(standing);
    if (day == null) return;
    await repo
        .pledge(widget.appeal.id, userId: user.id, fullName: user.fullName, bloodType: user.bloodType, plannedDate: day)
        .timeout(actionTimeout);
    if (!mounted) return;
    showDone(context, l10n.pledgeDone);
    await offerReminders(context, user);
  }

  Future<void> _changeDay(DateTime current) async {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final repo = context.read<AppealRepository>();
    final standing = await _mayPledge();
    if (!mounted) return;
    if (standing == null) {
      final latest = DonorStandingScope.of(context);
      final kept = latest != null && latest.confirmed;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(kept ? l10n.notEligibleNow : l10n.cannotConfirmBody), backgroundColor: AppTheme.error,
      ));
      return;
    }
    final day = await _pickDay(standing, current: current);
    if (day == null || DateUtils.isSameDay(day, current)) return;
    await repo.changePledgeDate(widget.appeal.id, standing.user.id, day).timeout(actionTimeout);
    if (mounted) showDone(context, l10n.pledgeMoved(DateFormat('EEE, d MMM', locale).format(day)));
  }

  Future<void> _withdraw(String userId) async {
    final l10n = AppLocalizations.of(context)!;
    final repo = context.read<AppealRepository>();
    final done = await confirmAction(
      context,
      title: l10n.withdrawPledge,
      message: l10n.withdrawPledgeConfirm,
      confirmLabel: l10n.withdrawPledge,
      action: () => repo.withdrawPledge(widget.appeal.id, userId),
    );
    if (done && mounted) showDone(context, l10n.pledgeWithdrawn);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.read<AuthBloc>().state;
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final appeal = widget.appeal;
    final status = appeal.displayStatus(DateTime.now());
    final locale = Localizations.localeOf(context).languageCode;
    if (status != 'active') {
      return CPlusCard(
        child: Row(children: [
          Icon(status == 'fulfilled' ? Icons.check_circle_rounded : Icons.info_outline_rounded,
              color: status == 'fulfilled' ? AppTheme.ok : AppTheme.muted),
          const SizedBox(width: 12),
          Expanded(child: Text(status == 'fulfilled' ? l10n.appealFulfilledMessage : l10n.appealClosedMessage)),
        ]),
      );
    }

    return LiveData<DateTime?>(
      create: () => context.read<AppealRepository>().pledgedDateStream(appeal.id, auth.userId),
      watch: (appeal.id, auth.userId),
      loading: const SizedBox(height: 52, child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
      builder: (context, pledgedDate) {
        if (pledgedDate == null) {
          final standing = DonorStandingScope.of(context);
          final note = standing == null ? null : _whyNot(standing);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ActionButton(
              label: l10n.iCanDonate,
              icon: Icons.volunteer_activism_outlined,
              color: AppTheme.emergency,
              onPressed: standing == null || note != null ? null : _pledge,
            ),
            const SizedBox(height: 8),
            note ?? Text(l10n.canYouDonate, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
          ]);
        }
        return CPlusCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.check_circle_rounded, color: AppTheme.ok),
              const SizedBox(width: 10),
              Expanded(
                child: Text(l10n.respondedMessage(DateFormat('EEEE, d MMM yyyy', locale).format(pledgedDate)),
                    style: Theme.of(context).textTheme.titleSmall),
              ),
            ]),
            const SizedBox(height: 10),
            Text(l10n.pledgeAtCounter(displayBloodType(appeal.bloodType)), style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 14),
            ActionButton(label: l10n.changeDate, icon: Icons.edit_calendar_outlined, onPressed: () => _changeDay(pledgedDate)),
            const SizedBox(height: 4),
            Wrap(alignment: WrapAlignment.spaceBetween, children: [
              TextButton.icon(
                onPressed: () => context.push('/profile/qr'),
                icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                label: Text(l10n.myQrCode),
              ),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: AppTheme.muted),
                onPressed: () => _withdraw(auth.userId),
                child: Text(l10n.iCanNoLongerDonate),
              ),
            ]),
          ]),
        );
      },
    );
  }
}

/// Picks the day to go, with the blood bank's phone and hours above the
/// calendar so nobody promises a day it is closed.
class _DayDialog extends StatefulWidget {
  final AppealModel appeal;
  final DateTime start;
  final PledgeDays days;
  const _DayDialog({required this.appeal, required this.start, required this.days});

  @override
  State<_DayDialog> createState() => _DayDialogState();
}

class _DayDialogState extends State<_DayDialog> {
  late DateTime _day = widget.start;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      contentPadding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      title: Text(l10n.canYouDonate, style: Theme.of(context).textTheme.titleMedium),
      content: SizedBox(
        width: 330,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: AppealHours(widget.appeal, linkToHelp: false)),
            CalendarDatePicker(
              initialDate: widget.start, firstDate: widget.days.first, lastDate: widget.days.last,
              onDateChanged: (day) => setState(() => _day = day),
            ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        ElevatedButton(onPressed: () => Navigator.pop(context, _day), child: Text(MaterialLocalizations.of(context).okButtonLabel)),
      ],
    );
  }
}
