import 'package:blood_donation_admin/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

DeferralModel _deferral(DateTime? until, {String status = 'active', String reason = 'low_haemoglobin'}) => DeferralModel(
      id: 'd', userId: 'u', reason: reason, deferredUntil: until,
      recordedBy: 'a', createdAt: DateTime(2026, 11, 1), status: status,
    );

void main() {
  final today = DateTime(2026, 11, 2, 10);

  test('a deferral keeps the donor out until the day it ends, not on that day', () {
    final d = _deferral(DateTime(2026, 12, 2, 18));
    expect(d.blocks(DateTime(2026, 12, 1, 23)), isTrue);
    expect(d.blocks(DateTime(2026, 12, 2, 8)), isFalse);
  });

  test('a permanent deferral always applies, and a cancelled one never does', () {
    expect(_deferral(null).blocks(DateTime(2030)), isTrue);
    expect(_deferral(null, status: 'cancelled').blocks(today), isFalse);
  });

  test('the deferral reported is the one keeping the donor out longest', () {
    final short = _deferral(DateTime(2026, 11, 9));
    final long = _deferral(DateTime(2027, 2, 1));
    final over = _deferral(DateTime(2026, 10, 1));
    expect(DeferralModel.blocking([short, long, over], today), long);
    expect(DeferralModel.blocking([long, _deferral(null)], today)!.permanent, isTrue);
    expect(DeferralModel.blocking([over], today), isNull);
  });

  test('admins are told about a deferral before recording a donation', () {
    final reason = DonorEligibility.reasonNotEligible(
      dateOfBirth: DateTime(1995), nextEligibleDate: null, on: today,
      deferrals: [_deferral(DateTime(2026, 12, 2))],
    );
    expect(reason, 'Deferred until 2 Dec 2026: Low haemoglobin.');
  });

  test('a deferral that has ended no longer stops a donation', () {
    final reason = DonorEligibility.reasonNotEligible(
      dateOfBirth: DateTime(1995), nextEligibleDate: null, on: today,
      deferrals: [_deferral(DateTime(2026, 10, 30))],
    );
    expect(reason, isNull);
  });

  test('every reason has English and Malay wording', () {
    for (final (en, ms) in DeferralModel.reasons.values) {
      expect(en, isNotEmpty);
      expect(ms, isNotEmpty);
    }
  });
}
