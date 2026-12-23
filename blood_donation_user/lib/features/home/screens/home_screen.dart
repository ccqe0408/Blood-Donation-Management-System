import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';

import '../../../features/auth/bloc/auth_bloc.dart';
import '../../../features/auth/bloc/auth_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/cplus.dart';
import '../../../shared/donor_notes.dart';
import '../../../shared/donor_plans.dart';
import '../../../shared/donor_standing_scope.dart';
import '../../../shared/eligibility_text.dart';
import '../../../shared/failure.dart';
import '../../../shared/quick_actions.dart';
import '../../shell/app_shell.dart';
import '../../events/widgets/event_card.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final authState = context.watch<AuthBloc>().state;
    if (authState is! AuthAuthenticated) return const SizedBox.shrink();
    final userId = authState.userId;

    return StreamBuilder<UserModel?>(
      stream: context.read<UserRepository>().userStream(userId),
      builder: (context, userSnap) {
        final user = userSnap.data;
        return ListView(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
          children: [
            // ── Greeting row: avatar, name, bell ──
            Row(children: [
              InitialsAvatar(name: user?.fullName ?? ''),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  l10n.welcomeBack(user?.fullName ?? ''),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: AppTheme.ink, height: 1.3),
                ),
              ),
              const SizedBox(width: 12),
              const NotificationBell(),
            ]),
            const SizedBox(height: 18),
            _SaveLocationOnce(userId: userId),
            const _VerifyEmailBanner(),

            // ── The dark hero card: when can I give? ──
            const _GivingCard(),
            const SizedBox(height: 18),

            // ── For two days after giving blood: how to look after oneself ──
            const _Aftercare(),

            // ── The most pressing appeal the donor's blood can help, and
            //    their next booked event or pledge ──
            LiveData<DonorPlans>(
              create: () => donorPlansStream(
                userId: userId,
                bookings: context.read<BookingRepository>(),
                events: context.read<EventRepository>(),
                appeals: context.read<AppealRepository>(),
              ),
              watch: userId,
              loading: const SizedBox.shrink(),
              onProblem: const _UrgentAppeal(pledged: {}),
              builder: (context, plans) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _UrgentAppeal(pledged: {for (final p in plans.pledges) p.appeal.id}),
                _NextPlan(plans: plans),
              ]),
            ),

            // ── Events near you ──
            CPlusCard(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SectionHeader(l10n.drivesNearYou, action: l10n.seeAll, onAction: () => context.go('/events')),
                LiveData<List<EventModel>>(
                  create: () => context.read<EventRepository>().recommendedEventsStream(user?.location),
                  watch: user?.location,
                  loading: const Padding(padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(strokeWidth: 2))),
                  builder: (context, events) => events.isEmpty
                      ? Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(l10n.noUpcomingEvents, style: Theme.of(context).textTheme.bodyMedium))
                      : Column(children: [
                          for (var i = 0; i < events.length.clamp(0, 4); i++) ...[
                            if (i > 0) const Divider(),
                            _DriveRow(event: events[i], from: user?.location),
                          ],
                        ]),
                ),
              ]),
            ),
            const SizedBox(height: 18),

            // ── More for you: plain rows, no icon tiles ──
            CPlusCard(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                // My QR code is already the hero card's button.
                _LinkRow(icon: Icons.lightbulb_outline_rounded, label: l10n.donationTips, onTap: () => context.push('/profile/tips')),
                const Divider(indent: 56),
                _LinkRow(icon: Icons.menu_book_outlined, label: l10n.appGuide, onTap: () => context.push('/profile/guide')),
                const Divider(indent: 56),
                _LinkRow(icon: Icons.support_agent_rounded, label: l10n.helpContact, onTap: () => context.push('/profile/help')),
              ]),
            ),
          ],
        );
      },
    );
  }
}

/// One event in "Events near you". The list is ordered by distance when the
/// donor's location is known, so the distance is shown to explain the order.
class _DriveRow extends StatelessWidget {
  final EventModel event;
  final GeoPoint? from;
  const _DriveRow({required this.event, this.from});

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).languageCode;
    final origin = from;
    final km = origin == null
        ? null
        : Geolocator.distanceBetween(origin.latitude, origin.longitude, event.location.latitude, event.location.longitude) / 1000;
    return InkWell(
      // Pushed, so that going back returns here and not to the event list.
      onTap: () => context.push('/events/${event.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(children: [
          DateBlock(date: event.startTime, locale: locale),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(event.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: AppTheme.ink)),
              const SizedBox(height: 2),
              Text('${DateFormat('EEE', locale).format(event.startTime)} · ${DateFormat('h:mm a', locale).format(event.startTime)}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 2),
              Row(children: [
                Expanded(
                  child: Text(event.locationName,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted)),
                ),
                if (km != null) ...[
                  const SizedBox(width: 8),
                  Text('${km.toStringAsFixed(km < 10 ? 1 : 0)} km',
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.inkSecondary, fontFeatures: [FontFeature.tabularFigures()])),
                ],
              ]),
              NotThatDayYet(event.startTime),
            ]),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 20),
        ]),
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const _LinkRow({required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: AppTheme.inkSecondary),
      title: Text(label),
      trailing: const Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 20),
      onTap: onTap,
    );
  }
}

/// The most pressing open appeal the donor can answer before its deadline and
/// has not pledged to yet, with the crimson "I'll donate" button. Nothing when
/// there is none, or while it is not certain that they may donate.
class _UrgentAppeal extends StatelessWidget {
  /// The appeals the donor has already pledged to.
  final Set<String> pledged;
  const _UrgentAppeal({required this.pledged});

  static const _rank = {'critical': 0, 'high': 1, 'normal': 2};

  @override
  Widget build(BuildContext context) {
    final standing = DonorStandingScope.of(context);
    if (standing == null || !standing.confirmed) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    return LiveData<List<AppealModel>>(
      create: () => context.read<AppealRepository>().openAppealsStream(),
      loading: const SizedBox.shrink(),
      onProblem: const SizedBox.shrink(),
      builder: (context, open) {
        final now = DateTime.now();
        final appeals = open.where((a) => !pledged.contains(a.id) && standing.canHelp(a, now)).toList()
          ..sort((a, b) {
            final byUrgency = (_rank[a.urgency] ?? 2).compareTo(_rank[b.urgency] ?? 2);
            return byUrgency != 0 ? byUrgency : a.expiredAt.compareTo(b.expiredAt);
          });
        if (appeals.isEmpty) return const SizedBox.shrink();
        final appeal = appeals.first;
        final progress = appeal.unitsNeeded > 0 ? appeal.unitsCollected / appeal.unitsNeeded : 0.0;
        final locale = Localizations.localeOf(context).languageCode;
        return Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: CPlusCard(
            onTap: () => context.push('/emergency/${appeal.id}'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(children: [
                BloodTypeTag(appeal.bloodType, urgent: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                      appeal.isUrgent
                          ? l10n.urgentNeed(displayBloodType(appeal.bloodType))
                          : appeal.isLowInventory
                              ? l10n.lowStockNeed(displayBloodType(appeal.bloodType))
                              : l10n.urgentBloodNeeded(displayBloodType(appeal.bloodType)),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(appeal.hospital, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted)),
                  ]),
                ),
                const SizedBox(width: 8),
                StatusChip(label: DateFormat('EEE, d MMM', locale).format(appeal.expiredAt), tone: ChipTone.crimson),
              ]),
              const SizedBox(height: 16),
              ThinBar(value: progress),
              const SizedBox(height: 8),
              Text(l10n.unitsProgress(appeal.unitsCollected, appeal.unitsNeeded), style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppTheme.crimson, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(48)),
                onPressed: () => context.push('/emergency/${appeal.id}'),
                child: Text(l10n.iCanDonate),
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// Asks a donor who has not opened Firebase's verification link to do so,
/// until they have or close it. Not a gate: older accounts never got the email.
class _VerifyEmailBanner extends StatefulWidget {
  const _VerifyEmailBanner();
  @override
  State<_VerifyEmailBanner> createState() => _VerifyEmailBannerState();
}

class _VerifyEmailBannerState extends State<_VerifyEmailBanner> {
  bool _hidden = false;
  bool _busy = false;

  Future<void> _run(Future<void> Function(AuthRepository auth, ScaffoldMessengerState messenger, AppLocalizations l10n) action) async {
    final auth = context.read<AuthRepository>();
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context)!;
    setState(() => _busy = true);
    try {
      await action(auth, messenger, l10n);
    } catch (e) {
      if (mounted) showFailure(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.read<AuthRepository>();
    if (_hidden || !auth.needsEmailVerification) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    final email = auth.currentUser?.email ?? '';
    return Card(
      margin: const EdgeInsets.only(bottom: 18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.mark_email_unread_outlined, color: AppTheme.info),
            const SizedBox(width: 8),
            Expanded(child: Text(l10n.verifyEmailTitle, style: const TextStyle(fontWeight: FontWeight.w600))),
            IconButton(icon: const Icon(Icons.close, size: 18), tooltip: l10n.close, onPressed: () => setState(() => _hidden = true)),
          ]),
          Text(l10n.verifyEmailBody(email), style: Theme.of(context).textTheme.bodyMedium),
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            TextButton(
              onPressed: _busy ? null : () => _run((auth, messenger, l10n) async {
                await auth.sendEmailVerification();
                messenger.showSnackBar(SnackBar(content: Text(l10n.verificationSent(email))));
              }),
              child: Text(l10n.resendEmail),
            ),
            TextButton(
              onPressed: _busy ? null : () => _run((auth, messenger, l10n) async {
                if (await auth.checkEmailVerified()) {
                  if (mounted) setState(() => _hidden = true);
                } else {
                  messenger.showSnackBar(SnackBar(content: Text(l10n.notVerifiedYet)));
                }
              }),
              child: Text(l10n.iHaveVerified),
            ),
          ]),
        ]),
      ),
    );
  }
}

//// Saves the donor's location (when they have already allowed location access)
/// so "Recommended" can sort events by distance. Writes only after a real move.
class _SaveLocationOnce extends StatefulWidget {
  final String userId;
  const _SaveLocationOnce({required this.userId});
  @override
  State<_SaveLocationOnce> createState() => _SaveLocationOnceState();
}

class _SaveLocationOnceState extends State<_SaveLocationOnce> {
  @override
  void initState() {
    super.initState();
    _save();
  }

  Future<void> _save() async {
    try {
      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.always && permission != LocationPermission.whileInUse) return;
      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      final users = context.read<UserRepository>();
      final current = GeoPoint(position.latitude, position.longitude);
      final user = await users.getUser(widget.userId);
      if (DonorStats.shouldSaveLocation(user?.location, current)) {
        await users.updateLocation(widget.userId, current);
      }
    } catch (e) {
      // Location is a convenience; without it events sort by time.
      debugPrint('Home: location could not be saved: $e');
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}


/// Whether the donor may give blood today, decided by the same check as
/// booking and pledging; if not, from when or why not. And what they have
/// given so far.
class _GivingCard extends StatelessWidget {
  const _GivingCard();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final standing = DonorStandingScope.of(context);
    // Until it is known, show nothing rather than "Eligible · 0 donations",
    // which would be wrong for anyone who has given before.
    if (standing == null) {
      return const HeroCard(
        child: SizedBox(
          height: 196,
          child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))),
        ),
      );
    }
    final now = DateTime.now();
    final stats = standing.stats(now);
    final reason = standing.check(now);
    final bloodType = standing.user.bloodType;

    final String label;
    final String value;
    String? detail;
    StatusChip? chip;
    (String, VoidCallback)? action;
    var waiting = false;
    void help() => context.push('/profile/help');
    if (standing.deactivated) {
      label = l10n.notEligibleNow;
      value = l10n.deactivatedTitle;
    } else if (!standing.confirmed) {
      label = l10n.cannotConfirm;
      value = '–';
      detail = l10n.cannotConfirmBody;
      action = (l10n.retry, () => DonorStandingScope.refresh(context));
    } else if (reason == null) {
      label = l10n.youCanDonateNow;
      value = l10n.eligible;
    } else if (reason.kind == IneligibleKind.recovering || reason.kind == IneligibleKind.deferred) {
      waiting = true;
      final entry = stats.deferred ? Deferral.longest(standing.deferrals, now)?.id : null;
      if (entry != null) action = (l10n.viewDetails, () => context.push('/profile/deferrals/$entry'));
      label = stats.deferred ? l10n.deferredNextDonationFrom : l10n.nextDonationFrom;
      value = DateFormat('d MMM', locale).format(stats.nextEligibleDate ?? reason.until!);
      chip = StatusChip(
        label: l10n.recoveryDaysLeft(stats.daysLeft(now)),
        tone: stats.deferred ? ChipTone.wait : ChipTone.crimson,
        onNight: true,
      );
    } else if (reason.kind == IneligibleKind.deferredForGood) {
      label = l10n.notEligibleNow;
      value = l10n.deferredLabel;
      final entry = Deferral.longest(standing.deferrals, now);
      action = entry?.id != null && entry!.forGood
          ? (l10n.viewDetails, () => context.push('/profile/deferrals/${entry.id}'))
          : (l10n.contactBloodBank, help);
    } else {
      label = l10n.notEligibleNow;
      value = '';
      detail = ineligibilityText(l10n, reason, locale);
      action = switch (reason.kind) {
        IneligibleKind.noBloodType || IneligibleKind.underweight => (l10n.editProfile, () => context.push('/profile/edit')),
        IneligibleKind.tooOldFirstTime => (l10n.contactBloodBank, help),
        _ => null,
      };
    }
    final progress = waiting ? stats.recoveryProgress(now) : null;
    final long = value.length > 9;
    return HeroCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.nightMuted)),
              if (value.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: long ? 28 : 46,
                    fontWeight: FontWeight.w300,
                    height: 1.05,
                    letterSpacing: long ? -0.8 : -2,
                    color: Colors.white,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
              if (detail != null) ...[
                const SizedBox(height: 8),
                Text(detail, style: const TextStyle(fontSize: 16, height: 1.4, color: Colors.white)),
              ],
              if (chip != null) ...[const SizedBox(height: 12), chip],
              if (action != null) ...[const SizedBox(height: 14), NightButton(label: action.$1, onPressed: action.$2)],
            ]),
          ),
          if (progress != null) ...[
            const SizedBox(width: 12),
            RecoveryRing(
              progress: progress,
              center: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('${stats.recoveryDays() - stats.daysLeft(now)}',
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w400, letterSpacing: -0.6, color: Colors.white, height: 1.1, fontFeatures: [FontFeature.tabularFigures()])),
                Text(l10n.ofDays(stats.recoveryDays()), style: const TextStyle(fontSize: 11, color: AppTheme.nightMuted)),
              ]),
            ),
          ],
        ]),
        const SizedBox(height: 18),
        const HeroDivider(),
        const SizedBox(height: 14),
        Row(children: [
          if (bloodType.isNotEmpty) ...[
            BloodTypeTag(bloodType, onNight: true, height: 26),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(
              '${l10n.donationsCount(stats.donationCount)} · ${l10n.mlGiven(stats.totalVolumeMl)}',
              maxLines: 2,
              style: const TextStyle(fontSize: 13, color: AppTheme.nightMuted),
            ),
          ),
          const SizedBox(width: 8),
          NightButton(label: l10n.myQrCode, icon: Icons.qr_code_2_rounded, onPressed: () => context.push('/profile/qr')),
        ]),
      ]),
    );
  }
}

/// The next day the donor means to give blood: a booked event or a pledge,
/// whichever comes first.
class _NextPlan extends StatelessWidget {
  final DonorPlans plans;
  const _NextPlan({required this.plans});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final now = DateTime.now();
    final booking = UpcomingBooking.find(plans.bookings, plans.events, now);
    final pledge = plans.pledges.upcoming(now).firstOrNull;
    if (booking == null && pledge == null) return const SizedBox.shrink();
    final pledgeFirst = booking == null || (pledge != null && pledge.plannedDate.isBefore(booking.event.startTime));
    final day = pledgeFirst ? pledge!.plannedDate : booking.event.startTime;
    final days = UpcomingBooking.daysFrom(now, day);
    final soon = days <= 1;
    final when = switch (days) { 0 => l10n.today, 1 => l10n.tomorrow, _ => DateFormat('EEE, d MMM', locale).format(day) };
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: CPlusCard(
        padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
        onTap: () => context.push(pledgeFirst ? '/emergency/${pledge!.appeal.id}' : '/events/${booking.event.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          // Says what this card is: without it a bare date and place
          // could be any event.
          Row(children: [
            Icon(pledgeFirst ? Icons.volunteer_activism_outlined : Icons.event_available_rounded,
                size: 18, color: soon ? AppTheme.wait : AppTheme.ok),
            const SizedBox(width: 8),
            Expanded(child: Text(pledgeFirst ? l10n.yourNextPledge : l10n.yourNextBooking, style: Theme.of(context).textTheme.titleSmall)),
            if (soon) StatusChip(label: when, tone: ChipTone.wait),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            DateBlock(date: day, locale: locale),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(pledgeFirst ? l10n.pledgeFor(displayBloodType(pledge!.appeal.bloodType)) : booking.event.name,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 2),
                // A pledge is for a day; only an event has a time.
                Text(pledgeFirst ? when : '$when · ${DateFormat('h:mm a', locale).format(day)}', style: Theme.of(context).textTheme.bodyMedium),
                Text(pledgeFirst ? pledge!.appeal.hospital : booking.event.locationName,
                    maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 22),
          ]),
        ]),
      ),
    );
  }
}

/// What to do in the first two days after giving blood, in the words of the
/// Donation Tips page, with the blood bank's phone a tap away.
class _Aftercare extends StatelessWidget {
  const _Aftercare();

  @override
  Widget build(BuildContext context) {
    final standing = DonorStandingScope.of(context);
    if (standing == null || !DonorStats.justDonated(standing.records, DateTime.now())) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: CPlusCard(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.aftercareTitle, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          NoteLine(icon: Icons.water_drop_outlined, text: l10n.tipFluidsDesc),
          NoteLine(icon: Icons.healing_outlined, text: l10n.tipBandageDesc),
          NoteLine(icon: Icons.no_drinks_outlined, text: l10n.tipAlcoholDesc),
          NoteLine(icon: Icons.sick_outlined, text: l10n.aftercareUnwell),
          LiveData<BloodBankContact>(
            create: () => context.read<ContactRepository>().contactStream(),
            loading: const SizedBox.shrink(),
            onProblem: const SizedBox.shrink(),
            builder: (context, contact) => contact.phone.isEmpty
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: 4, bottom: 8),
                    child: OutlinedButton.icon(
                      onPressed: () => openExternal(context, contact.telUri, l10n.cannotOpenLink),
                      icon: const Icon(Icons.call_outlined, size: 18),
                      label: Text(l10n.callBloodBank),
                    ),
                  ),
          ),
        ]),
      ),
    );
  }
}
