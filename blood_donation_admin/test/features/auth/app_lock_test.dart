import 'package:blood_donation_admin/features/auth/bloc/auth_bloc.dart';
import 'package:blood_donation_admin/features/auth/bloc/auth_event.dart';
import 'package:blood_donation_admin/features/auth/bloc/auth_state.dart';
import 'package:blood_donation_admin/features/auth/widgets/app_lock.dart';
import 'package:blood_donation_admin/repositories/repositories.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _User implements User {
  @override
  String get uid => 'a1';
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Auth implements AuthRepository {
  @override
  User? get currentUser => _User();
  @override
  Future<void> signOut() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Admins implements AdminRepository {
  @override
  Future<AdminModel?> getAdmin(String id) async =>
      AdminModel(id: id, fullName: 'Siti', email: 's@example.com', role: 'admin', createdAt: DateTime(2026));
  @override
  Future<void> noteSignIn(AdminModel admin, {bool always = false}) async {}
  @override
  Stream<AdminModel?> watchAdmin(String uid) => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Phone implements PhoneLock {
  bool hasLock;
  bool opens = true;
  int asked = 0;
  _Phone({this.hasLock = true});
  @override
  Future<bool> get isSet async => hasLock;
  @override
  Future<bool> ask() async {
    asked++;
    return opens;
  }
}

void main() {
  late DateTime now;
  late AuthBloc bloc;

  Future<void> start(WidgetTester tester, _Phone phone) async {
    now = DateTime(2026, 12, 20, 10);
    bloc = AuthBloc(authRepository: _Auth(), adminRepository: _Admins());
    addTearDown(bloc.close);
    await tester.pumpWidget(BlocProvider.value(
      value: bloc,
      child: MaterialApp(
        builder: (_, child) => AppLock(phoneLock: phone, clock: () => now, enabled: true, child: child!),
        home: const Text('donors'),
      ),
    ));
    bloc.add(AuthCheckRequested());
    await tester.pumpAndSettle();
  }

  Future<void> away(WidgetTester tester, Duration time) async {
    for (final s in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    now = now.add(time);
    for (final s in [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('stays covered after 5 minutes away until the phone is unlocked', (tester) async {
    final phone = _Phone();
    await start(tester, phone);
    expect(phone.asked, 1, reason: 'asked once when started with someone signed in');
    expect(find.text('Locked'), findsNothing);

    await away(tester, const Duration(minutes: 4));
    expect(phone.asked, 1);

    phone.opens = false;
    await away(tester, const Duration(minutes: 6));
    expect(find.text('Locked'), findsOneWidget);
    phone.opens = true;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Locked'), findsNothing);
    expect(bloc.state, isA<AuthAuthenticated>());
  });

  testWidgets('a phone with no lock signs out after 5 minutes away', (tester) async {
    await start(tester, _Phone(hasLock: false));
    expect(bloc.state, isA<AuthAuthenticated>());
    await away(tester, const Duration(minutes: 6));
    expect(bloc.state, isA<AuthError>());
    expect(find.text('Locked'), findsNothing);
  });
}
