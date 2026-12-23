import 'package:blood_donation_user/features/auth/screens/register_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a password needs 8 characters, with a letter and a number', () {
    expect(isStrongPassword('donor123'), isTrue);
    expect(isStrongPassword('Darah2026!'), isTrue);
    expect(isStrongPassword('abc123'), isFalse);
    expect(isStrongPassword('password'), isFalse);
    expect(isStrongPassword('12345678'), isFalse);
  });
}
