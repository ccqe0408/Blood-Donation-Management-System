import 'package:blood_donation_user/config/shared_page.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a shared page waits through signing in and filling in details, then opens once', () {
    final shared = SharedPage();
    expect(shared.redirect('/events/e1', '/login', ready: false, shown: '/events/e1'), '/login');
    expect(shared.redirect('/login', null, ready: false, shown: '/events/e1'), isNull);
    expect(shared.redirect('/home', '/profile-setup', ready: false, shown: '/login'), '/profile-setup');
    // Asked again while the page is being opened, it must not fall back to Home.
    for (final shown in ['/profile-setup', '/profile-setup', '/events/e1']) {
      expect(shared.redirect('/profile-setup', '/home', ready: true, shown: shown), '/events/e1');
      expect(shared.redirect('/events/e1', null, ready: true, shown: shown), isNull);
    }
    expect(shared.redirect('/home', null, ready: true, shown: '/events/e1'), isNull);
    expect(shared.redirect('/home', null, ready: true, shown: '/home'), isNull);
  });

  test('only events and appeals are remembered', () {
    final shared = SharedPage();
    shared.redirect('/profile/donations', '/login', ready: false, shown: '/');
    expect(shared.redirect('/login', '/home', ready: true, shown: '/login'), '/home');
    shared.redirect('/emergency/a1', '/login', ready: false, shown: '/');
    expect(shared.redirect('/login', '/home', ready: true, shown: '/login'), '/emergency/a1');
  });
}
