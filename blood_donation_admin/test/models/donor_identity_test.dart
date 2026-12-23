import 'package:flutter_test/flutter_test.dart';
import 'package:blood_donation_admin/models/donor_identity.dart';

void main() {
  group('DonorIdentity', () {
    test('formats a MyKad number as printed on the card', () {
      expect(DonorIdentity.format('900101145678'), '900101-14-5678');
      expect(DonorIdentity.format('A1234567'), 'A1234567');
    });

    test('masks all but the last four characters', () {
      expect(DonorIdentity.mask('900101145678'), '******-**-5678');
      expect(DonorIdentity.mask('A1234567'), '****4567');
      expect(DonorIdentity.mask('A12'), 'A12');
      expect(DonorIdentity.mask(''), '');
    });

    test('reads an IC or passport the way it is stored', () {
      expect(DonorIdentity.idQuery('900101-14-5678'), '900101145678');
      expect(DonorIdentity.idQuery(' 900101 14 5678 '), '900101145678');
      expect(DonorIdentity.idQuery('tk1234567'), 'TK1234567');
    });

    test('reads a Blood No the way it is stored', () {
      expect(DonorIdentity.bloodNoQuery('BD-1A2B3C'), 'BD-1A2B3C');
      expect(DonorIdentity.bloodNoQuery('bd1a2b3c'), 'BD-1A2B3C');
      expect(DonorIdentity.bloodNoQuery('bd 1a2b3c'), 'BD-1A2B3C');
      expect(DonorIdentity.bloodNoQuery('900101145678'), isNull);
    });
  });
}
