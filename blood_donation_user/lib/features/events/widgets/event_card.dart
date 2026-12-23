import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/cplus.dart';
import '../../../shared/donor_standing_scope.dart';
import '../../../shared/location_helper.dart';

/// One event in a list: the date first (what donors scan for), then the
/// name, where it is and how far, and whether there is still room.
class EventCard extends StatelessWidget {
  final EventModel event;
  final VoidCallback onTap;
  final double? distanceKm;

  /// The donor holds a place.
  final bool booked;
  const EventCard({super.key, required this.event, required this.onTap, this.distanceKm, this.booked = false});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).languageCode;
    final time = '${DateFormat('EEE', locale).format(event.startTime)} · '
        '${DateFormat('h:mm a', locale).format(event.startTime)} – ${DateFormat('h:mm a', locale).format(event.endTime)}';
    return CPlusCard(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
      onTap: onTap,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        DateBlock(date: event.startTime, locale: locale),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(event.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(time, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 2),
            Row(children: [
              Expanded(
                child: Text(event.locationName,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppTheme.muted)),
              ),
              if (distanceKm != null) ...[
                const SizedBox(width: 8),
                Text(kmText(distanceKm!),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.inkSecondary, fontFeatures: [FontFeature.tabularFigures()])),
              ],
            ]),
            NotThatDayYet(event.startTime),
            if (booked || event.spotsLeft != null) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (booked) StatusChip(label: l10n.booked, tone: ChipTone.ok),
                if (event.isFull)
                  StatusChip(label: l10n.full, tone: ChipTone.muted)
                else if (event.spotsLeft != null)
                  StatusChip(label: l10n.spotsLeft(event.spotsLeft!), tone: event.spotsLeft! <= 5 ? ChipTone.wait : ChipTone.ok),
              ]),
            ],
          ]),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 2, left: 4),
          child: Icon(Icons.chevron_right_rounded, color: AppTheme.muted, size: 22),
        ),
      ]),
    );
  }
}

/// Says the donor may not give blood yet on [day], and from when; nothing when
/// that day is free.
class NotThatDayYet extends StatelessWidget {
  final DateTime day;
  const NotThatDayYet(this.day, {super.key});

  @override
  Widget build(BuildContext context) {
    final from = DonorStandingScope.of(context)?.blockedUntil(day);
    if (from == null) return const SizedBox.shrink();
    final date = DateFormat('d MMM yyyy', Localizations.localeOf(context).languageCode).format(from);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(AppLocalizations.of(context)!.notThatDayYet(date),
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppTheme.wait)),
    );
  }
}

/// Day and month, the way a paper calendar shows them. Shared by every list
/// of dated things (events, bookings, donations) so they read alike.
class DateBlock extends StatelessWidget {
  final DateTime date;
  final String locale;
  const DateBlock({super.key, required this.date, required this.locale});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 54,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(color: AppTheme.brandSoft, borderRadius: BorderRadius.circular(14)),
      child: Column(children: [
        Text(DateFormat('d', locale).format(date),
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w400, height: 1.05, letterSpacing: -0.6, color: AppTheme.brandPressed, fontFeatures: [FontFeature.tabularFigures()])),
        const SizedBox(height: 2),
        Text(DateFormat('MMM', locale).format(date),
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppTheme.brandPressed)),
      ]),
    );
  }
}
