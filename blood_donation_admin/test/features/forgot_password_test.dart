import 'package:blood_donation_admin/app.dart';
import 'package:blood_donation_admin/features/auth/bloc/auth_bloc.dart';
import 'package:blood_donation_admin/features/auth/bloc/auth_event.dart';
import 'package:blood_donation_admin/repositories/repositories.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _SignedOut implements AuthRepository {
  @override
  User? get currentUser => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Records each reset asked for; [failWith] makes Firebase refuse it.
class _Admins implements AdminRepository {
  final resets = <String>[];
  String? failWith;
  @override
  Future<void> resetAdminPassword(String email) async {
    if (failWith != null) throw FirebaseAuthException(code: failWith!);
    resets.add(email);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<_Admins> _openLogin(WidgetTester tester, {String? failWith}) async {
  final auth = _SignedOut();
  final admins = _Admins()..failWith = failWith;
  await tester.pumpWidget(MultiRepositoryProvider(
    providers: [
      RepositoryProvider<AuthRepository>.value(value: auth),
      RepositoryProvider<AdminRepository>.value(value: admins),
    ],
    child: BlocProvider(
      create: (_) => AuthBloc(authRepository: auth, adminRepository: admins)..add(AuthCheckRequested()),
      child: const AdminAppView(),
    ),
  ));
  await tester.pumpAndSettle();
  return admins;
}

Future<void> _askForReset(WidgetTester tester, String email) async {
  await tester.enterText(find.byType(TextFormField).at(0), email);
  await tester.tap(find.text('Forgot password?'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Send reset link'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('any admin can ask for a reset link, without being looked up first', (tester) async {
    final admins = await _openLogin(tester);
    await _askForReset(tester, 'siti@example.com');
    expect(admins.resets, ['siti@example.com']);
    expect(find.text('Check your email'), findsOneWidget);
  });

  testWidgets('an unknown email gets the same answer as a known one', (tester) async {
    await _openLogin(tester, failWith: 'user-not-found');
    await _askForReset(tester, 'nobody@example.com');
    expect(find.text('Check your email'), findsOneWidget);
  });

  testWidgets('says why when Firebase refuses', (tester) async {
    await _openLogin(tester, failWith: 'too-many-requests');
    await _askForReset(tester, 'siti@example.com');
    expect(find.text('Too many tries. Wait a few minutes and try again.'), findsOneWidget);
    expect(find.text('Check your email'), findsNothing);
  });

  testWidgets('does not send to something that is not an email', (tester) async {
    final admins = await _openLogin(tester);
    await _askForReset(tester, 'siti');
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(admins.resets, isEmpty);
  });
}
