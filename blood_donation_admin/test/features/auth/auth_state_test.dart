import 'package:blood_donation_admin/features/auth/bloc/auth_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a donation record is changed by whoever entered it, or a super admin', () {
    for (final role in ['admin', 'staff']) {
      final account = AuthAuthenticated(userId: 'a1', role: role);
      expect(account.canChange('a1'), isTrue);
      expect(account.canChange('someone-else'), isFalse);
    }
    const superAdmin = AuthAuthenticated(userId: 's1', role: 'super_admin');
    expect(superAdmin.canChange('someone-else'), isTrue);
  });
}
