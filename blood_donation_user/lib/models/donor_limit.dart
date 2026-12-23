import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// What still stops a person donating, kept by IC or passport rather than by
/// account (donorLimits/{identityId}): deleting the account and registering
/// again does not lose it. Staff write it; the donor only reads their own.
class DonorLimit extends Equatable {
  /// The first day they may donate again, or null when nothing holds them.
  final DateTime? earliestDate;

  /// Deferred with no end date.
  final bool permanent;

  /// The blood bank deactivated the person's account.
  final bool deactivated;

  const DonorLimit({this.earliestDate, this.permanent = false, this.deactivated = false});

  static const none = DonorLimit();

  factory DonorLimit.fromMap(Map<String, dynamic>? data) => DonorLimit(
        earliestDate: (data?['earliestDate'] as Timestamp?)?.toDate(),
        permanent: data?['permanent'] == true,
        deactivated: data?['deactivated'] == true,
      );

  @override
  List<Object?> get props => [earliestDate, permanent, deactivated];
}
