// Renders the admin app's sign-in and its C+ building blocks with sample data
// as PNGs under test_screens/goldens, to look at the design without Firebase.
// Most admin screens read Firestore directly, so the dashboard and the record
// screen are shown through their parts (overview card, donor card) here.
// Not part of `flutter test` (which runs test/ only). Run:
//   flutter test test_screens --update-goldens
import 'dart:io';

import 'package:blood_donation_admin/app.dart';
import 'package:blood_donation_admin/config/theme.dart';
import 'package:blood_donation_admin/features/auth/bloc/auth_bloc.dart';
import 'package:blood_donation_admin/features/auth/bloc/auth_event.dart';
import 'package:blood_donation_admin/features/dashboard/widgets/kpi_row.dart';
import 'package:blood_donation_admin/features/events/widgets/donor_hero_card.dart';
import 'package:blood_donation_admin/features/shell/admin_tab_bar.dart';
import 'package:blood_donation_admin/models/models.dart';
import 'package:blood_donation_admin/repositories/repositories.dart';
import 'package:blood_donation_admin/shared/cplus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

class _SignedOut implements AuthRepository {
  @override
  User? get currentUser => null;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Admins implements AdminRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _loadFonts() async {
  final geist = FontLoader('Geist')..addFont(rootBundle.load('assets/fonts/Geist-Regular.ttf'));
  await geist.load();
  // flutter_tester lives under <flutter>/bin/cache/artifacts/engine/...
  final exe = Platform.resolvedExecutable.replaceAll(r'\', '/');
  final artifacts = exe.substring(0, exe.indexOf('/artifacts/') + '/artifacts'.length);
  final icons = File('$artifacts/material_fonts/materialicons-regular.otf');
  if (icons.existsSync()) {
    final bytes = icons.readAsBytesSync();
    await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  }
}

void main() {
  setUpAll(_loadFonts);

  void phone(WidgetTester tester) {
    debugDisableShadows = false;
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
  }

  testWidgets('admin sign in', (tester) async {
    phone(tester);
    final auth = _SignedOut();
    final admins = _Admins();
    await tester.pumpWidget(RepaintBoundary(
      child: MultiRepositoryProvider(
        providers: [
          RepositoryProvider<AuthRepository>.value(value: auth),
          RepositoryProvider<AdminRepository>.value(value: admins),
        ],
        child: BlocProvider(
          create: (_) => AuthBloc(authRepository: auth, adminRepository: admins)..add(AuthCheckRequested()),
          child: const AdminAppView(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(RepaintBoundary).first, matchesGoldenFile('goldens/admin_login.png'));
    debugDisableShadows = true;
  });

  testWidgets('admin dashboard and record parts', (tester) async {
    phone(tester);
    final donor = UserModel(
      id: 'u1', fullName: 'Nurul Aina binti Hassan', icPassport: '990312105678', bloodNo: 'BD-F462BC',
      bloodType: 'A+', bloodTypeConfirmed: true, weightKg: 58, createdAt: DateTime(2026, 1, 1),
      contactAddress: '', postcode: '', mobile: '', race: '',
    );
    await tester.pumpWidget(RepaintBoundary(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: Scaffold(
          appBar: AppBar(title: const Text('Today')),
          body: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 24), children: [
            const OverviewHero(cells: [
              OverviewFigure(label: 'Donations today', value: '26'),
              OverviewFigure(label: 'Collected this month', value: '41.4', unit: 'L'),
              OverviewFigure(label: 'Events today', value: '2', note: '3 upcoming'),
              OverviewFigure(label: 'Active appeals', value: '2', accent: true),
            ]),
            const SizedBox(height: 18),
            const SectionHeader('Record donation'),
            DonorHeroCard(donor: donor),
            const SizedBox(height: 14),
            const Align(alignment: Alignment.centerLeft, child: StatusChip(label: 'Next eligible 24 Feb 2027', tone: ChipTone.info)),
            const SizedBox(height: 14),
            ElevatedButton(onPressed: () {}, child: const Text('Record and next donor')),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: () {}, child: const Text('Defer (cannot donate today)')),
          ]),
          bottomNavigationBar: AdminTabBar(currentIndex: 0, onTap: (_) {}, openAppeals: 2),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await expectLater(find.byType(RepaintBoundary).first, matchesGoldenFile('goldens/admin_dashboard_parts.png'));
    debugDisableShadows = true;
  });
}
