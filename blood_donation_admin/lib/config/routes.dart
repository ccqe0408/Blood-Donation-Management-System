import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';
import '../features/auth/screens/admin_login_screen.dart';
import '../features/shell/admin_shell.dart';
import '../features/dashboard/screens/dashboard_screen.dart';
import '../features/dashboard/screens/alerts_screen.dart';
import '../features/dashboard/screens/all_donations_screen.dart';
import '../features/events/screens/event_list_screen.dart';
import '../features/events/screens/event_detail_screen.dart';
import '../features/events/screens/record_donation_screen.dart';
import '../features/events/screens/event_donation_history_screen.dart';
import '../features/events/screens/donation_detail_screen.dart';
import '../features/events/screens/edit_donation_screen.dart';
import '../features/events/screens/event_donors_screen.dart';
import '../features/emergency/screens/appeal_list_screen.dart';
import '../features/emergency/screens/appeal_detail_screen.dart';
import '../features/settings/screens/change_password_screen.dart';
import '../features/settings/screens/settings_screen.dart';
import '../features/auth/bloc/auth_bloc.dart';
import '../features/auth/bloc/auth_state.dart';

/// Where an admin on [path] should be sent, or null to let them stay.
String? adminRedirect({required bool resolving, required bool authenticated, required String path}) {
  if (resolving) return null;
  final signingIn = path == '/login';
  if (!authenticated) return signingIn ? null : '/login';
  if (signingIn) return '/today';
  return null;
}

/// Built once for the life of the app; [refresh] fires on every sign-in state
/// change and re-runs the redirect, so the admin's place in the app is kept.
///
/// Each page loads what it shows from the ids in its address. Only the donor a
/// form opens with travels as `extra`, so no one's id is put in an address.
GoRouter createAdminRouter({required AuthBloc authBloc, required Listenable refresh}) {
  return GoRouter(
    initialLocation: '/login',
    refreshListenable: refresh,
    redirect: (context, state) => adminRedirect(
      resolving: authBloc.state is AuthInitial,
      authenticated: authBloc.state is AuthAuthenticated,
      path: state.uri.path,
    ),
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const AdminLoginScreen()),
      ShellRoute(
        builder: (_, __, child) => AdminShell(child: child),
        routes: [
          GoRoute(path: '/today', builder: (_, __) => const DashboardScreen(), routes: [
            GoRoute(path: 'alerts', builder: (_, state) => AlertsScreen(showCollection: state.uri.queryParameters['tab'] == 'collection')),
            GoRoute(path: 'donations', builder: (_, __) => const DonationsScreen()),
          ]),
          GoRoute(path: '/events', builder: (_, __) => const EventListScreen(), routes: [
            GoRoute(path: ':eventId', builder: (_, state) => AdminEventDetailScreen(eventId: state.pathParameters['eventId']!), routes: [
              GoRoute(path: 'record', builder: (_, state) => RecordDonationScreen(
                eventId: state.pathParameters['eventId']!, userId: state.extra as String?,
              )),
              GoRoute(path: 'scan', builder: (_, state) => EventScanScreen(eventId: state.pathParameters['eventId']!)),
              GoRoute(path: 'donors/:list', builder: (_, state) => EventDonorsScreen(
                eventId: state.pathParameters['eventId']!, list: state.pathParameters['list']!,
              )),
              GoRoute(path: 'history', builder: (_, state) => EventDonationHistoryScreen(eventId: state.pathParameters['eventId']!)),
            ]),
          ]),
          GoRoute(path: '/donations/:donationId', builder: (_, state) => DonationDetailScreen(donationId: state.pathParameters['donationId']!), routes: [
            GoRoute(path: 'edit', builder: (_, state) => EditDonationScreen(donationId: state.pathParameters['donationId']!)),
          ]),
          GoRoute(path: '/appeals', builder: (_, __) => const AppealListScreen(), routes: [
            GoRoute(path: 'scan', builder: (_, state) => AppealScanScreen(hospital: state.uri.queryParameters['hospital'])),
            GoRoute(path: ':appealId', builder: (_, state) => AppealDetailScreen(appealId: state.pathParameters['appealId']!), routes: [
              GoRoute(path: 'scan', builder: (_, state) => AppealScanScreen(appealId: state.pathParameters['appealId']!)),
              GoRoute(path: 'record', builder: (_, state) {
                final donor = state.extra as Map?;
                return RecordDonationScreen(
                  appealId: state.pathParameters['appealId']!,
                  userId: donor?['userId'] as String?, bloodType: donor?['bloodType'] as String?,
                );
              }),
            ]),
          ]),
          GoRoute(path: '/account', builder: (_, __) => const AccountScreen(), routes: [
            GoRoute(path: 'password', builder: (_, __) => const ChangePasswordScreen()),
          ]),
        ],
      ),
    ],
  );
}
