import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/stream_view.dart';

/// Everything that happens at one event, live.
typedef OnSite = ({
  OnSiteSummary summary,
  List<CheckInModel> checkIns,
  List<DonationRecordModel> donations,
  List<DeferralModel> deferrals,
});

class OnSiteView extends StatelessWidget {
  final String eventId;
  final Widget Function(BuildContext context, OnSite data) builder;
  const OnSiteView({super.key, required this.eventId, required this.builder});

  @override
  Widget build(BuildContext context) {
    final onSite = context.read<OnSiteRepository>();
    return StreamView<List<BookingModel>>(
      stream: () => context.read<EventRepository>().eventBookingsStream(eventId),
      builder: (context, bookings) => StreamView<List<CheckInModel>>(
        stream: () => onSite.checkInsStream(eventId),
        builder: (context, checkIns) => StreamView<List<DonationRecordModel>>(
          stream: () => context.read<DonationRepository>().eventDonationsStream(eventId),
          builder: (context, all) => StreamView<List<DeferralModel>>(
            stream: () => onSite.eventDeferralsStream(eventId),
            builder: (context, deferrals) {
              final donations = all.where((d) => d.status != 'cancelled').toList();
              return builder(context, (
                checkIns: checkIns, donations: donations, deferrals: deferrals,
                summary: OnSiteSummary.from(
                  bookedUserIds: bookings.map((b) => b.userId).toSet(),
                  checkIns: checkIns,
                  donatedUserIds: donations.map((d) => d.userId).toSet(),
                  deferredUserIds: deferrals.map((d) => d.userId).toSet(),
                ),
              ));
            },
          ),
        ),
      ),
    );
  }
}

/// "just now", "12 min", "1 h 5 min".
String waitedText(Duration waited) {
  if (waited.inMinutes < 1) return 'just now';
  if (waited.inMinutes < 60) return '${waited.inMinutes} min';
  final minutes = waited.inMinutes % 60;
  return '${waited.inHours} h${minutes == 0 ? '' : ' $minutes min'}';
}

/// How long ago [since] was, kept up to date while it is on screen.
class WaitedSince extends StatefulWidget {
  final DateTime since;
  const WaitedSince(this.since, {super.key});
  @override
  State<WaitedSince> createState() => _WaitedSinceState();
}

class _WaitedSinceState extends State<WaitedSince> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text(waitedText(DateTime.now().difference(widget.since)));
}
