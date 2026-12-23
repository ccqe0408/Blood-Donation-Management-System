import 'package:blood_donation_user/config/routes.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? redirect(String path, {bool resolving = false, bool authenticated = true, bool? profileCompleted = true, bool? privacyAccepted = true}) =>
      appRedirect(resolving: resolving, authenticated: authenticated, profileCompleted: profileCompleted, privacyAccepted: privacyAccepted, path: path);

  test('leaves the donor where they are while sign-in or the profile is still loading', () {
    expect(redirect('/home', resolving: true, authenticated: false), isNull);
    expect(redirect('/login', resolving: true, profileCompleted: null), isNull);
  });

  test('sends a signed-out donor to login, but lets them reach register', () {
    expect(redirect('/home', authenticated: false), '/login');
    expect(redirect('/profile-setup', authenticated: false), '/login');
    expect(redirect('/register', authenticated: false), isNull);
    expect(redirect('/login', authenticated: false), isNull);
  });

  test('keeps a donor with an unfinished profile on profile setup', () {
    expect(redirect('/home', profileCompleted: false), '/profile-setup');
    expect(redirect('/login', profileCompleted: false), '/profile-setup');
    expect(redirect('/profile-setup', profileCompleted: false), isNull);
  });

  test('anyone may read the privacy notice, signed in or not', () {
    expect(redirect('/privacy', authenticated: false), isNull);
    expect(redirect('/privacy', privacyAccepted: false), isNull);
  });

  test('a donor who has not agreed to the current privacy notice must agree first', () {
    expect(redirect('/home', privacyAccepted: false), '/consent');
    expect(redirect('/profile-setup', privacyAccepted: false, profileCompleted: false), '/consent');
    expect(redirect('/consent', privacyAccepted: false), isNull);
    expect(redirect('/consent'), '/home');
    expect(redirect('/consent', profileCompleted: false), '/profile-setup');
  });

  test('takes a signed-in donor off the sign-in pages', () {
    expect(redirect('/login'), '/home');
    expect(redirect('/register'), '/home');
    expect(redirect('/profile-setup'), '/home');
    expect(redirect('/profile'), isNull);
  });
}
