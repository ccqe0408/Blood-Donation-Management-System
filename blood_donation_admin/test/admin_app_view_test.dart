import 'package:blood_donation_admin/app.dart';
import 'package:blood_donation_admin/features/auth/bloc/auth_bloc.dart';
import 'package:blood_donation_admin/features/auth/bloc/auth_event.dart';
import 'package:blood_donation_admin/repositories/repositories.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

/// Nobody signed in, and every sign-in attempt is refused as a wrong password.
class _RefusingAuthRepository implements AuthRepository {
  @override
  User? get currentUser => null;

  @override
  Future<UserCredential> signIn(String email, String password) async =>
      throw FirebaseAuthException(code: 'wrong-password');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _UnusedAdminRepository implements AdminRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('a failed login keeps what the admin typed and says why', (tester) async {
    final auth = _RefusingAuthRepository();
    final admins = _UnusedAdminRepository();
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

    await tester.enterText(find.byType(TextFormField).at(0), 'admin@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'not-my-password');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('admin@example.com'), findsOneWidget);
    expect(find.textContaining('password'), findsWidgets);
  });
}
