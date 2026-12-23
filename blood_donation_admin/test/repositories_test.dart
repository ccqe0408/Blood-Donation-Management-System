import 'package:blood_donation_admin/models/models.dart';
import 'package:blood_donation_admin/repositories/donation_repository.dart';
import 'package:blood_donation_admin/repositories/donor_limit_sync.dart';
import 'package:blood_donation_admin/repositories/on_site_repository.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 20, 10);

DonationRecordModel _gave(String userId, {String status = 'active', bool counts = true, DateTime? on}) => DonationRecordModel(
      id: userId, userId: userId, eventId: 'e', bloodType: 'O+', volumeMl: 450, donationDate: on ?? _now,
      location: '', eventName: '', recordedBy: 'a', createdAt: _now, status: status, countsTowardAppeal: counts);

UserModel _donor({bool deactivated = false, int? weightKg}) => UserModel(
      id: 'u', fullName: 'Test Donor', icPassport: '950101105677', bloodType: 'O+', createdAt: _now, contactAddress: '',
      postcode: '', mobile: '', race: '', dateOfBirth: DateTime(1995), weightKg: weightKg,
      deactivated: deactivated, deactivationReason: deactivated ? 'Two accounts' : null);

void main() {
  test('a fulfilled appeal thanks those who gave and stands down those yet to come', () {
    final (:gave, :stillToCome) = fulfilledAudience(
      donations: [_gave('gave'), _gave('walkin'), _gave('excluded', counts: false), _gave('mistake', status: 'cancelled')],
      pledgedUserIds: ['gave', 'excluded', 'mistake', 'waiting'],
    );
    expect(gave, {'gave', 'walkin'});
    expect(stillToCome, {'mistake', 'waiting'});
  });

  DonorStatus status(UserModel donor, {List<DonationRecordModel> donations = const [], DonorLimit limit = const DonorLimit()}) =>
      DonorStatus.of(donor, DonorEntries(donations, const []), limit, _now);

  test('a donor with nothing against them may donate', () => expect(status(_donor()).canDonate, isTrue));

  test('a switched-off donor may not, under this account or an older one', () {
    final off = status(_donor(deactivated: true));
    expect(off.switchedOff, isTrue);
    expect(off.problem, contains('Two accounts'));
    expect(status(_donor(), limit: const DonorLimit(deactivated: true)).switchedOff, isTrue);
  });

  test('a donation given under a deleted account still counts', () {
    expect(status(_donor(), limit: DonorLimit(earliestDate: DateTime(2027, 2, 1))).problem, contains('1 Feb 2027'));
  });

  test('a donor who has just been weighed is not held to the weight in the profile', () {
    final light = status(_donor(weightKg: 40));
    expect(light.problem, contains('45 kg'));
    expect(light.problemBesidesWeight, isNull);
    final both = status(_donor(weightKg: 40), donations: [_gave('u', on: DateTime(2026, 12, 1))]);
    expect(both.problemBesidesWeight, isNotNull);
  });
}
