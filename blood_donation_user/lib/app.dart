import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:go_router/go_router.dart';
import 'l10n/app_localizations.dart';
import 'config/app_scope.dart';
import 'config/app_session.dart';
import 'config/theme.dart';
import 'config/routes.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/bloc/auth_event.dart';
import 'repositories/deferral_repository.dart';
import 'repositories/repositories.dart';
import 'shared/failure.dart';
import 'shared/services/notification_service.dart';
import 'shared/services/reminder_sync.dart';

class BloodDonationApp extends StatelessWidget {
  const BloodDonationApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider(create: (_) => AuthRepository()),
        RepositoryProvider(create: (_) => UserRepository()),
        RepositoryProvider(create: (_) => EventRepository()),
        RepositoryProvider(create: (_) => BookingRepository()),
        RepositoryProvider(create: (_) => DonationRepository()),
        RepositoryProvider(create: (_) => AppealRepository()),
        RepositoryProvider(create: (_) => NotificationRepository()),
        RepositoryProvider(create: (_) => DeferralRepository()),
        RepositoryProvider(create: (_) => ReportRepository()),
        RepositoryProvider(create: (_) => ContactRepository()),
      ],
      child: Builder(
        builder: (context) {
          return BlocProvider(
            create: (context) => AuthBloc(
              authRepository: context.read<AuthRepository>(),
              userRepository: context.read<UserRepository>(),
            )..add(AuthCheckRequested()),
            child: AppView(notificationService: kIsWeb ? null : NotificationService()),
          );
        },
      ),
    );
  }
}

/// The app itself, below the repository and [AuthBloc] providers.
class AppView extends StatefulWidget {
  const AppView({super.key, this.notificationService});

  /// Registers this device for push messages; null (on the web, and in tests)
  /// skips registration.
  final NotificationService? notificationService;

  @override
  State<AppView> createState() => _AppViewState();
}

class _AppViewState extends State<AppView> with WidgetsBindingObserver {
  late final AppSession _session;
  late final GoRouter _router;
  String? _pushUserId;
  StreamSubscription<String>? _tokenRefreshSub;
  ReminderSync? _reminders;
  StreamSubscription<String>? _reminderTapSub;

  @override
  void initState() {
    super.initState();
    _session = AppSession(
      authBloc: context.read<AuthBloc>(),
      userRepository: context.read<UserRepository>(),
    );
    _router = createRouter(_session);
    _session.addListener(_syncPushToken);
    _syncPushToken();
    _session.addListener(_ensureIdentity);
    _ensureIdentity();
    final service = widget.notificationService;
    if (service != null) {
      _reminders = ReminderSync(
        scheduler: service,
        bookings: context.read<BookingRepository>(),
        events: context.read<EventRepository>(),
        donations: context.read<DonationRepository>(),
        deferrals: context.read<DeferralRepository>(),
        appeals: context.read<AppealRepository>(),
      );
      _reminderTapSub = service.tappedRoutes.listen(_openReminder);
      _session.addListener(_syncReminders);
      _syncReminders();
      WidgetsBinding.instance.addObserver(this);
    }
  }

  /// Keeps the phone's reminders for whoever is signed in, in their language,
  /// once their profile is known. Signing out clears them.
  void _syncReminders() {
    final profile = _session.profile;
    if (_session.isAuthenticated && profile == null) return;
    _reminders?.update(
      userId: _session.userId,
      language: profile?.language ?? 'en',
      enabled: profile?.remindersEnabled ?? true,
    );
    // A reminder that launched the app opens its page once the donor is in.
    if (!_session.isResolving && _session.profileCompleted == true) {
      final route = widget.notificationService?.takeLaunchRoute();
      if (route != null) _router.go(route);
    }
  }

  void _openReminder(String route) {
    if (_session.isAuthenticated && _session.profileCompleted == true) _router.go(route);
  }

  /// Back in the app, an event's time may have changed since the reminders
  /// were set.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _reminders?.refresh();
  }

  String? _identityUserId;

  /// Gives accounts made before the IC/passport and blood number registers
  /// their entries, once per sign-in.
  void _ensureIdentity() {
    final userId = _session.userId;
    if (userId == null || userId == _identityUserId) return;
    _identityUserId = userId;
    final users = context.read<UserRepository>();
    () async {
      try {
        final user = await users.getUser(userId);
        if (user != null) await users.ensureIdentity(user);
      } on FirebaseException catch (e) {
        debugPrint('Identity: Firestore error while registering IC/passport (${e.code}): ${e.message}');
      } catch (e, st) {
        debugPrint('Identity: could not register IC/passport: $e\n$st');
      }
    }();
  }

  /// Saves the device's push token against whoever is signed in, once per
  /// sign-in rather than on every rebuild.
  void _syncPushToken() {
    final userId = _session.userId;
    if (userId == _pushUserId) return;
    _pushUserId = userId;
    _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
    final service = widget.notificationService;
    if (userId == null || service == null) return;
    final users = context.read<UserRepository>();
    () async {
      try {
        final token = await service.getToken();
        if (token != null) await users.updateFcmToken(userId, token);
      } on FirebaseException catch (e) {
        debugPrint('FCM: Firestore error while saving push token (${e.code}): ${e.message}');
      } catch (e, st) {
        debugPrint('FCM: could not save push token: $e\n$st');
      }
    }();
    _tokenRefreshSub = service.onTokenRefresh.listen(
      (t) => users.updateFcmToken(userId, t).catchError(
        (Object e) => debugPrint('FCM: could not save refreshed push token: $e'),
      ),
    );
  }

  @override
  void dispose() {
    _session.removeListener(_syncPushToken);
    _session.removeListener(_ensureIdentity);
    _session.removeListener(_syncReminders);
    WidgetsBinding.instance.removeObserver(this);
    _reminderTapSub?.cancel();
    _reminders?.dispose();
    _tokenRefreshSub?.cancel();
    _router.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) {
        final profile = _session.profile;
        final language = profile?.language ?? _session.guestLanguage;
        return AppScope(
          session: _session,
          reminders: widget.notificationService,
          child: MaterialApp.router(
          debugShowCheckedModeBanner: false,
          title: 'Blood Donation',
          theme: AppTheme.lightTheme,
          routerConfig: _router,
          locale: language != null ? Locale(language) : null,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ms')],
          // Covers the pages, rather than replacing them, while it is worked out
          // where the donor belongs - so nothing underneath is torn down.
          builder: (context, child) => Stack(children: [
            child!,
            if (_session.isResolving) Positioned.fill(child: _Resolving(session: _session)),
          ]),
          ),
        );
      },
    );
  }
}

/// Covers the app while it finds out who the donor is. Without a connection
/// that may never end, so after a while it says so, with a way to try again or
/// to sign out.
class _Resolving extends StatefulWidget {
  final AppSession session;
  const _Resolving({required this.session});
  @override
  State<_Resolving> createState() => _ResolvingState();
}

class _ResolvingState extends State<_Resolving> {
  Timer? _timer;
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    _wait();
  }

  void _wait() {
    _timer?.cancel();
    _slow = false;
    _timer = Timer(LiveData.slowAfter, () {
      // Deleting an account is not waiting for a connection; it ends by itself.
      if (mounted && !widget.session.closingAccount) setState(() => _slow = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: !_slow
          ? const Center(child: CircularProgressIndicator())
          : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              LoadProblem(
                error: TimeoutException('Profile not read yet'),
                onRetry: () {
                  setState(_wait);
                  widget.session.retry();
                },
              ),
              TextButton(
                onPressed: () => context.read<AuthBloc>().add(AuthLogoutRequested()),
                child: Text(AppLocalizations.of(context)!.logout),
              ),
            ]),
    );
  }
}
