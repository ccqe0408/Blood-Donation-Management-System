import 'package:blood_donation_user/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 11, 3);
  DateTime? dob(String ic) => MyKad.dateOfBirth(ic, now: now);

  test('the first six digits are the date of birth', () {
    expect(dob('900101145678'), DateTime(1990, 1, 1));
    expect(dob('080229101234'), DateTime(2008, 2, 29));
  });

  test('a two-digit year that would make the holder under 10 is from the 1900s', () {
    expect(dob('160101145678'), DateTime(2016, 1, 1));
    expect(dob('170101145678'), DateTime(1917, 1, 1));
    expect(dob('550101145678'), DateTime(1955, 1, 1));
  });

  test('digits that are not a real date, or not 12 digits, give nothing', () {
    expect(dob('991399145678'), isNull);
    expect(dob('990231145678'), isNull);
    expect(dob('070229101234'), isNull);
    expect(dob('900001145678'), isNull);
    expect(dob('90010114567'), isNull);
    expect(dob('900101-14-5678'), isNull);
  });
}
