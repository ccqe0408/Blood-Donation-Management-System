import 'package:blood_donation_admin/features/auth/bloc/auth_bloc.dart';
import 'package:blood_donation_admin/features/auth/bloc/auth_event.dart';
import 'package:blood_donation_admin/features/settings/screens/change_password_screen.dart';
import 'package:blood_donation_admin/features/settings/screens/settings_screen.dart';
import 'package:blood_donation_admin/repositories/repositories.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _SignedInUser implements User {
  @override
  String get uid => 'super1';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SignedInAuth implements AuthRepository {
  bool signedOut = false;
  @override
  Future<void> signOut() async => signedOut = true;
  @override
  User? get currentUser => _SignedInUser();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Admins implements AdminRepository {
  final String role;
  _Admins([this.role = 'super_admin']);
  @override
  Future<AdminModel?> getAdmin(String adminId) async => AdminModel(
        id: adminId, fullName: 'Siti Aminah', email: 'siti@example.com', role: role, createdAt: DateTime(2026, 1, 1));
  @override
  Future<void> noteSignIn(AdminModel admin, {bool always = false}) async {}
  @override
  Stream<AdminModel?> watchAdmin(String uid) => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('settings shows the admin\'s own profile and leaves account management to the web console', (tester) async {
    final auth = _SignedInAuth();
    final admins = _Admins();
    await tester.pumpWidget(MultiRepositoryProvider(
      providers: [
        RepositoryProvider<AuthRepository>.value(value: auth),
        RepositoryProvider<AdminRepository>.value(value: admins),
      ],
      child: BlocProvider(
        create: (_) => AuthBloc(authRepository: auth, adminRepository: admins)..add(AuthCheckRequested()),
        child: const MaterialApp(home: Scaffold(body: AccountScreen())),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Siti Aminah'), findsOneWidget);
    expect(find.text('siti@example.com'), findsOneWidget);
    expect(find.text('Admin Management'), findsNothing);

    expect(find.text('Change password'), findsOneWidget);
    expect(find.text('Send password reset email'), findsNothing);
    expect(find.textContaining('Best on a computer'), findsOneWidget);

    // One tap does not sign out: staff are asked first.
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stay signed in'));
    await tester.pumpAndSettle();
    expect(auth.signedOut, isFalse);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out').last);
    await tester.pumpAndSettle();
    expect(auth.signedOut, isTrue);
  });

  testWidgets('staff, who cannot sign in to the web console, are not shown it', (tester) async {
    final auth = _SignedInAuth();
    final admins = _Admins('staff');
    await tester.pumpWidget(BlocProvider(
      create: (_) => AuthBloc(authRepository: auth, adminRepository: admins)..add(AuthCheckRequested()),
      child: const MaterialApp(home: Scaffold(body: AccountScreen())),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Staff'), findsOneWidget);
    expect(find.text('Web console'), findsNothing);
  });

  test('a new password needs 8 characters, a letter and a number', () {
    expect(passwordProblem('abc123'), isNotNull);
    expect(passwordProblem('abcdefgh'), isNotNull);
    expect(passwordProblem('12345678'), isNotNull);
    expect(passwordProblem('abcd1234'), isNull);
  });
}
