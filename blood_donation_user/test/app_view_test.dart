import 'package:blood_donation_user/features/profile/screens/profile_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(DonorApp.registerFallbacks);

  testWidgets('a failed login keeps what the donor typed and says why', (tester) async {
    final app = DonorApp(signedIn: false);
    when(() => app.auth.signIn(any(), any())).thenAnswer((_) async => throw FirebaseAuthException(code: 'wrong-password'));
    await app.open(tester);
    await tester.enterText(find.byType(TextFormField).at(0), 'donor@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'not-my-password');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
    await DonorApp.settle(tester);

    expect(find.text('Email or password incorrect'), findsWidgets);
    expect(find.text('donor@example.com'), findsOneWidget);
  });

  testWidgets('switching language keeps the donor on the page they are on', (tester) async {
    final app = DonorApp();
    when(() => app.users.updateLanguage('u1', any())).thenAnswer((inv) async {
      app.profile.value = app.profile.value!.copyWith(language: inv.positionalArguments[1] as String);
    });
    await app.open(tester);
    await tester.tap(find.text('Profile').last);
    await DonorApp.settle(tester);
    expect(find.byType(ProfileScreen), findsOneWidget);

    await tester.tap(find.text('Language'));
    await DonorApp.settle(tester);

    verify(() => app.users.updateLanguage('u1', 'ms')).called(1);
    expect(find.byType(ProfileScreen), findsOneWidget);
    expect(find.text('Bahasa'), findsOneWidget);
  });
}
