import 'dart:async';

import '../models/models.dart';
import '../repositories/repositories.dart';

/// When the donor means to give blood: their event bookings, and the days they
/// pledged to go for an appeal.
class DonorPlans {
  final List<BookingModel> bookings;

  /// The booked events by id; null for one that no longer exists.
  final Map<String, EventModel?> events;
  final List<PledgedAppeal> pledges;

  /// The pledges could not be read, so [pledges] may be missing some.
  final bool pledgesFailed;
  const DonorPlans({required this.bookings, required this.events, this.pledges = const [], this.pledgesFailed = false});
}

/// Follows both together, starting once both have been read (or the pledges
/// have failed: the bookings are still worth showing).
Stream<DonorPlans> donorPlansStream({
  required String userId,
  required BookingRepository bookings,
  required EventRepository events,
  required AppealRepository appeals,
}) {
  List<BookingModel>? booked;
  var eventsById = <String, EventModel?>{};
  List<PledgedAppeal>? pledged;
  var pledgesFailed = false;
  StreamSubscription<void>? bookingSub;
  StreamSubscription<void>? pledgeSub;
  late final StreamController<DonorPlans> out;

  void emit() {
    if (out.isClosed || booked == null || (pledged == null && !pledgesFailed)) return;
    out.add(DonorPlans(bookings: booked!, events: eventsById, pledges: pledged ?? const [], pledgesFailed: pledgesFailed));
  }

  out = StreamController<DonorPlans>(
    onListen: () {
      bookingSub = bookings
          .userBookingsStream(userId)
          .asyncMap((b) async => (b, await events.getEvents(b.map((x) => x.eventId))))
          .listen((found) {
        booked = found.$1;
        eventsById = found.$2;
        emit();
      }, onError: out.addError);
      pledgeSub = appeals.myPledgesStream(userId).listen((p) {
        pledged = p;
        pledgesFailed = false;
        emit();
      }, onError: (_) {
        pledgesFailed = true;
        emit();
      });
    },
    onCancel: () {
      bookingSub?.cancel();
      pledgeSub?.cancel();
    },
  );
  return out.stream;
}
