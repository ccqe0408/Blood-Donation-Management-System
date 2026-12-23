import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// A donor arriving at an event, booked or walk-in. One per donor per event.
class CheckInModel extends Equatable {
  final String eventId;
  final String userId;
  final DateTime checkedInAt;
  final bool booked;

  const CheckInModel({required this.eventId, required this.userId, required this.checkedInAt, this.booked = false});

  static String idFor(String eventId, String userId) => '${eventId}_$userId';

  factory CheckInModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return CheckInModel(
      eventId: data['eventId'] ?? '',
      userId: data['userId'] ?? '',
      // A check-in just written locally has no server time yet.
      checkedInAt: (data['checkedInAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      booked: data['booked'] == true,
    );
  }

  @override
  List<Object?> get props => [eventId, userId, checkedInAt, booked];
}

/// Where an event stands on the day: who booked, who arrived, and of those,
/// who gave blood, who was deferred and who is still waiting.
class OnSiteSummary extends Equatable {
  final Set<String> bookedUserIds;
  /// First come first; those who donated or were deferred with no check-in last.
  final Set<String> arrivedUserIds;
  final Set<String> donatedUserIds;
  final Set<String> deferredUserIds;
  /// Donors checked in with no donation or deferral yet, first come first.
  final List<String> waitingUserIds;

  const OnSiteSummary({
    required this.bookedUserIds, required this.arrivedUserIds, required this.donatedUserIds,
    required this.deferredUserIds, required this.waitingUserIds,
  });

  int get booked => bookedUserIds.length;
  int get arrived => arrivedUserIds.length;
  int get donated => donatedUserIds.length;
  int get deferred => deferredUserIds.length;

  /// Booked donors who have not arrived; once the event is over, the no-shows.
  Set<String> get notArrivedUserIds => bookedUserIds.difference(arrivedUserIds);
  int get notArrived => notArrivedUserIds.length;

  factory OnSiteSummary.from({
    required Set<String> bookedUserIds,
    required Iterable<CheckInModel> checkIns,
    required Set<String> donatedUserIds,
    required Set<String> deferredUserIds,
  }) {
    final ordered = checkIns.toList()..sort((a, b) => a.checkedInAt.compareTo(b.checkedInAt));
    // A donation or deferral recorded without a check-in still means they came.
    final arrived = {...ordered.map((c) => c.userId), ...donatedUserIds, ...deferredUserIds};
    return OnSiteSummary(
      bookedUserIds: bookedUserIds,
      arrivedUserIds: arrived,
      donatedUserIds: donatedUserIds,
      deferredUserIds: deferredUserIds.difference(donatedUserIds),
      waitingUserIds: [
        for (final c in ordered)
          if (!donatedUserIds.contains(c.userId) && !deferredUserIds.contains(c.userId)) c.userId,
      ],
    );
  }

  @override
  List<Object?> get props => [bookedUserIds, arrivedUserIds, donatedUserIds, deferredUserIds, waitingUserIds];
}

/// How far a donor has come at an event: decides the one thing staff do next
/// after scanning them.
enum DonorStep {
  /// Just arrived and may give blood: check in.
  arrived,
  /// Just arrived but may not give blood.
  refused,
  /// Checked in, not yet donated or deferred.
  waiting,
  donated,
  deferred,
  /// The account is switched off: nothing can be done here.
  switchedOff;

  static DonorStep of({
    required bool switchedOff, required bool donated, required bool deferred, required bool checkedIn, required bool canDonate,
  }) {
    if (switchedOff) return DonorStep.switchedOff;
    if (donated) return DonorStep.donated;
    if (deferred) return DonorStep.deferred;
    if (checkedIn) return DonorStep.waiting;
    return canDonate ? DonorStep.arrived : DonorStep.refused;
  }
}
