import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'config/theme.dart';
import 'config/routes.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/auth/bloc/auth_event.dart';
import 'features/auth/bloc/auth_state.dart';
import 'features/auth/widgets/app_lock.dart';
import 'repositories/repositories.dart';

class BloodDonationAdminApp extends StatelessWidget {
  const BloodDonationAdminApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider(create: (_) => AuthRepository()),
        RepositoryProvider(create: (_) => AdminRepository()),
        RepositoryProvider(create: (_) => EventRepository()),
        RepositoryProvider(create: (_) => DonationRepository()),
        RepositoryProvider(create: (_) => AppealRepository()),
        RepositoryProvider(create: (_) => UserRepository()),
        RepositoryProvider(create: (_) => OnSiteRepository()),
      ],
      child: Builder(builder: (context) {
        return BlocProvider(
          create: (context) => AuthBloc(authRepository: context.read<AuthRepository>(), adminRepository: context.read<AdminRepository>())..add(AuthCheckRequested()),
          // The phone is passed to the next person: forget the donors seen.
          child: BlocListener<AuthBloc, AuthState>(
            listenWhen: (before, now) => before is AuthAuthenticated && now is! AuthAuthenticated,
            listener: (context, _) => context.read<UserRepository>().forget(),
            child: const AdminAppView(),
          ),
        );
      }),
    );
  }
}

/// The app itself, below the repository and [AuthBloc] providers.
class AdminAppView extends StatefulWidget {
  const AdminAppView({super.key});

  @override
  State<AdminAppView> createState() => _AdminAppViewState();
}

class _AdminAppViewState extends State<AdminAppView> {
  late final _AuthChanges _authChanges;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    final authBloc = context.read<AuthBloc>();
    _authChanges = _AuthChanges(authBloc.stream);
    _router = createAdminRouter(authBloc: authBloc, refresh: _authChanges);
  }

  @override
  void dispose() {
    _router.dispose();
    _authChanges.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      debugShowCheckedModeBanner: false,
      title: 'Blood Donation Admin', theme: AppTheme.lightTheme, routerConfig: _router,
      // Covers the pages, rather than replacing them, while the saved sign-in is
      // still being checked - so nothing underneath is torn down.
      builder: (context, child) => AppLock(child: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) => Stack(children: [
          child!,
          if (state is AuthInitial)
            const Positioned.fill(child: Scaffold(body: Center(child: CircularProgressIndicator()))),
        ]),
      )),
    );
  }
}

/// Notifies on every sign-in state change, for the router to re-check where
/// the admin belongs.
class _AuthChanges extends ChangeNotifier {
  _AuthChanges(Stream<AuthState> states) {
    _sub = states.listen((_) => notifyListeners());
  }

  late final StreamSubscription<AuthState> _sub;

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
