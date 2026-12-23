import 'package:go_router/go_router.dart';
import '../features/auth/screens/login_screen.dart';
import '../features/auth/screens/register_screen.dart';
import '../features/auth/screens/profile_setup_screen.dart';
import '../features/shell/app_shell.dart';
import '../features/home/screens/home_screen.dart';
import '../features/events/screens/events_screen.dart';
import '../features/events/screens/event_detail_screen.dart';
import '../features/emergency/screens/appeal_list_screen.dart';
import '../features/emergency/screens/appeal_detail_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import '../features/profile/screens/my_bookings_screen.dart';
import '../features/profile/screens/qr_code_screen.dart';
import '../features/profile/screens/donation_tips_screen.dart';
import '../features/profile/screens/app_guide_screen.dart';
import '../features/profile/screens/edit_profile_screen.dart';
import '../features/profile/screens/help_screen.dart';
import '../features/profile/screens/account_settings_screen.dart';
import '../features/donations/screens/donation_history_screen.dart';
import '../features/donations/screens/donation_detail_screen.dart';
import '../features/donations/screens/deferral_detail_screen.dart';
import '../features/notifications/screens/notifications_screen.dart';
import '../features/privacy/privacy_notice_screen.dart';
import 'app_session.dart';
import 'shared_page.dart';

/// Where a donor on [path] should be sent, or null to let them stay.
String? appRedirect({
  required bool resolving,
  required bool authenticated,
  required bool? profileCompleted,
  bool? privacyAccepted,
  bool needsRegistration = false,
  required String path,
}) {
  if (resolving) return null;
  // The notice is open to anyone, so it can be read before registering.
  if (path == '/privacy') return null;
  final isAuthPage = path == '/login' || path == '/register';
  if (!authenticated) return isAuthPage ? null : '/login';
  // The login exists but registration stopped before the donor's details were
  // saved: take them through the rest rather than to an empty home page.
  if (needsRegistration) return path == '/finish-registration' ? null : '/finish-registration';
  // Older accounts, and everyone after the notice changes, agree first.
  if (privacyAccepted == false) return path == '/consent' ? null : '/consent';
  if (profileCompleted == false) return path == '/profile-setup' ? null : '/profile-setup';
  if (isAuthPage || path == '/profile-setup' || path == '/consent' || path == '/finish-registration') return '/home';
  return null;
}

/// Built once for the life of the app; [session] changes re-run the redirect
/// rather than replacing the router, so the donor's place in the app is kept.
GoRouter createRouter(AppSession session) {
  final shared = SharedPage();
  String? rules(String path) => appRedirect(
        resolving: session.isResolving,
        authenticated: session.isAuthenticated,
        profileCompleted: session.profileCompleted,
        privacyAccepted: session.privacyAccepted,
        needsRegistration: session.needsRegistration,
        path: path,
      );
  late final GoRouter router;
  router = GoRouter(
    initialLocation: '/home',
    refreshListenable: session,
    redirect: (context, state) {
      final path = state.uri.path;
      if (session.isResolving) return null;
      return shared.redirect(path, rules(path),
          ready: rules('/home') == null, shown: router.routerDelegate.currentConfiguration.uri.path);
    },
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
      GoRoute(path: '/finish-registration', builder: (_, __) => const RegisterScreen(finishing: true)),
      GoRoute(path: '/profile-setup', builder: (_, __) => const ProfileSetupScreen()),
      GoRoute(path: '/privacy', builder: (_, __) => const PrivacyNoticeScreen()),
      GoRoute(path: '/consent', builder: (_, __) => const PrivacyNoticeScreen(asking: true)),
      ShellRoute(
        builder: (_, __, child) => AppShell(child: child),
        routes: [
          GoRoute(path: '/home', builder: (_, __) => const HomeScreen()),
          GoRoute(
            path: '/events',
            builder: (_, __) => const EventsScreen(),
            routes: [
              GoRoute(path: ':eventId', builder: (_, state) => EventDetailScreen(eventId: state.pathParameters['eventId']!)),
            ],
          ),
          GoRoute(
            path: '/emergency',
            builder: (_, __) => const AppealListScreen(),
            routes: [
              GoRoute(path: ':appealId', builder: (_, state) => AppealDetailScreen(appealId: state.pathParameters['appealId']!)),
            ],
          ),
          GoRoute(
            path: '/profile',
            builder: (_, __) => const ProfileScreen(),
            routes: [
              GoRoute(path: 'donations', builder: (_, __) => const DonationHistoryScreen(), routes: [
                GoRoute(path: ':donationId', builder: (_, state) => UserDonationDetailScreen(donationId: state.pathParameters['donationId']!)),
              ]),
              GoRoute(path: 'deferrals/:deferralId', builder: (_, state) => DeferralDetailScreen(deferralId: state.pathParameters['deferralId']!)),
              GoRoute(path: 'bookings', builder: (_, __) => const MyBookingsScreen()),
              GoRoute(path: 'qr', builder: (_, __) => const QrCodeScreen()),
              GoRoute(path: 'tips', builder: (_, __) => const DonationTipsScreen()),
              GoRoute(path: 'guide', builder: (_, __) => const AppGuideScreen()),
              GoRoute(path: 'edit', builder: (_, __) => const EditProfileScreen()),
              GoRoute(path: 'help', builder: (_, __) => const HelpScreen()),
              GoRoute(path: 'account', builder: (_, __) => const AccountSettingsScreen()),
            ],
          ),
          GoRoute(path: '/notifications', builder: (_, __) => const NotificationsScreen()),
        ],
      ),
    ],
  );
  return router;
}
