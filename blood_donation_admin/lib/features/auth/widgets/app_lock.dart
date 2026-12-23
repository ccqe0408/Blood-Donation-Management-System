import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:local_auth/local_auth.dart';
import '../../../config/theme.dart';
import '../../../shared/cplus.dart';
import '../bloc/auth_bloc.dart';
import '../bloc/auth_event.dart';
import '../bloc/auth_state.dart';

/// The phone's own lock: fingerprint, face or PIN.
class PhoneLock {
  const PhoneLock();

  /// Whether the phone has one set up.
  Future<bool> get isSet async {
    try {
      return await LocalAuthentication().isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  /// Asks for it; false when it was refused or put away.
  Future<bool> ask() async {
    try {
      return await LocalAuthentication().authenticate(
        localizedReason: 'Unlock the blood donation admin app',
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}

/// Covers the app when the phone was put away for more than [away], or when
/// the app is started again with someone still signed in: phones are shared at
/// the desk, and donors' details must not be open to whoever picks one up.
/// The phone's fingerprint or PIN opens it again. A phone with no lock of its
/// own asks for the password after [away] instead. Not used in a browser.
class AppLock extends StatefulWidget {
  final Widget child;
  final PhoneLock phoneLock;
  final Duration away;
  final DateTime Function() clock;
  final bool enabled;
  const AppLock({
    super.key, required this.child, this.phoneLock = const PhoneLock(), this.away = const Duration(minutes: 5),
    this.clock = DateTime.now, this.enabled = !kIsWeb,
  });

  @override
  State<AppLock> createState() => _AppLockState();
}

class _AppLockState extends State<AppLock> with WidgetsBindingObserver {
  DateTime? _leftAt;
  bool _locked = false;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.enabled) return;
    if (state == AppLifecycleState.hidden || state == AppLifecycleState.paused) {
      _leftAt ??= widget.clock();
    } else if (state == AppLifecycleState.resumed) {
      final left = _leftAt;
      _leftAt = null;
      final signedIn = context.read<AuthBloc>().state is AuthAuthenticated;
      if (left != null && !_locked && signedIn && widget.clock().difference(left) > widget.away) _lock(afterAway: true);
    }
  }

  Future<void> _lock({required bool afterAway}) async {
    // Covered first: nothing may show while the phone is being asked.
    setState(() => _locked = true);
    final auth = context.read<AuthBloc>();
    if (await widget.phoneLock.isSet) return _unlock();
    if (!mounted) return;
    if (afterAway) {
      // Signing out takes the cover away (see build).
      auth.add(const AuthLogoutRequested(
        reason: 'Signed out after 5 minutes away, because this phone has no screen lock. Set one up to unlock the app with it instead.',
      ));
    } else {
      setState(() => _locked = false);
    }
  }

  Future<void> _unlock() async {
    if (_asking) return;
    _asking = true;
    final ok = await widget.phoneLock.ask();
    _asking = false;
    if (ok && mounted) setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) { if (state is! AuthAuthenticated && _locked) setState(() => _locked = false); },
      child: BlocListener<AuthBloc, AuthState>(
        // Straight from the check at start-up to signed in: a saved sign-in,
        // not someone who has just typed their password.
        listenWhen: (before, now) => widget.enabled && before is AuthInitial && now is AuthAuthenticated,
        listener: (_, __) => _lock(afterAway: false),
        child: Stack(children: [
          ExcludeFocus(excluding: _locked, child: ExcludeSemantics(excluding: _locked, child: widget.child)),
          if (_locked) Positioned.fill(child: _LockScreen(onUnlock: _unlock)),
        ]),
      ),
    );
  }
}

class _LockScreen extends StatelessWidget {
  final VoidCallback onUnlock;
  const _LockScreen({required this.onUnlock});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthBloc>().state;
    final who = auth is AuthAuthenticated ? (auth.name.isEmpty ? auth.email : auth.name) : '';
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const BrandMark(size: 52),
              const SizedBox(height: 18),
              Text('Locked', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 6),
              Text('Signed in as $who', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted)),
              const SizedBox(height: 24),
              ElevatedButton.icon(onPressed: onUnlock, icon: const Icon(Icons.lock_open_outlined), label: const Text('Unlock')),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => context.read<AuthBloc>().add(const AuthLogoutRequested()),
                child: const Text('Sign in as someone else'),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
