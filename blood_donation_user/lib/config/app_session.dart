import 'dart:async';

import 'package:flutter/foundation.dart';

import '../features/auth/bloc/auth_bloc.dart';
import '../features/auth/bloc/auth_state.dart';
import '../models/models.dart';
import '../repositories/repositories.dart';

/// Who is signed in and their profile, as one long-lived object the router
/// listens to. Navigation therefore survives sign-in and profile changes
/// instead of being rebuilt by them.
class AppSession extends ChangeNotifier {
  AppSession({required AuthBloc authBloc, required UserRepository userRepository})
      : _userRepository = userRepository {
    _onAuthState(authBloc.state);
    _authSub = authBloc.stream.listen(_onAuthState);
  }

  final UserRepository _userRepository;
  late final StreamSubscription<AuthState> _authSub;
  StreamSubscription<UserModel?>? _profileSub;

  bool _checkingAuth = true;
  String? _userId;
  UserModel? _profile;
  bool _profileLoaded = false;
  String? _guestLanguage;
  bool _closingAccount = false;

  /// The language chosen on the sign-in pages, or last used by a donor who has
  /// signed out; null to follow the phone.
  String? get guestLanguage => _guestLanguage;

  void setGuestLanguage(String language) {
    _guestLanguage = language;
    notifyListeners();
  }

  /// Set while the donor's account is being deleted, so that losing the
  /// profile part-way is not taken for an unfinished registration.
  bool get closingAccount => _closingAccount;
  set closingAccount(bool closing) {
    _closingAccount = closing;
    notifyListeners();
  }

  bool get isAuthenticated => _userId != null;
  String? get userId => _userId;
  UserModel? get profile => _profile;

  /// True while it is not yet known where the donor belongs: the sign-in check
  /// at launch, or loading the profile just after signing in.
  bool get isResolving => _checkingAuth || (isAuthenticated && !_profileLoaded) || _closingAccount;

  /// Signed in, but registration stopped before the profile was saved.
  bool get needsRegistration => isAuthenticated && _profileLoaded && _profile == null;

  /// Null when there is no profile document to judge by.
  bool? get profileCompleted => _profile?.profileCompleted;

  /// Null when there is no profile document to judge by.
  bool? get privacyAccepted => _profile?.hasCurrentPrivacyConsent;

  void _onAuthState(AuthState state) {
    _checkingAuth = state is AuthInitial;
    final userId = state is AuthAuthenticated ? state.userId : null;
    if (userId != _userId) {
      _userId = userId;
      _profile = null;
      _profileLoaded = false;
      _closingAccount = false;
      _listenToProfile();
    }
    notifyListeners();
  }

  /// Reads the profile again after it could not be reached.
  void retry() => _listenToProfile();

  void _listenToProfile() {
    _profileSub?.cancel();
    _profileSub = null;
    final userId = _userId;
    if (userId == null) return;
    _profileSub = _userRepository.userStream(userId).listen((profile) {
      _profile = profile;
      _profileLoaded = true;
      // Kept for after signing out, or once the account is deleted.
      if (profile != null) _guestLanguage = profile.language;
      notifyListeners();
    }, onError: (Object e) => debugPrint('Session: profile could not be read: $e'));
  }

  @override
  void dispose() {
    _authSub.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}
