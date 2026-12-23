import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/errors.dart';
import '../../../repositories/repositories.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepository;
  final AdminRepository _adminRepository;
  StreamSubscription<AdminModel?>? _account;

  static const _switchedOff = 'This admin account has been switched off. Ask a super admin.';
  static const _notAdmin = 'This account is not an admin account.';
  /// Where the rules refuse the read, the two cannot be told apart.
  static const _refused = 'This account cannot use the admin app: it has been switched off, or it is not an admin account. Ask a super admin.';

  AuthBloc({required AuthRepository authRepository, required AdminRepository adminRepository})
      : _authRepository = authRepository, _adminRepository = adminRepository, super(AuthInitial()) {
    on<AuthCheckRequested>(_onCheckRequested);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
    on<AuthAccountChanged>(_onAccountChanged);
  }

  static bool _isRefusal(Object e) => e is FirebaseException && e.plugin == 'cloud_firestore' && e.code == 'permission-denied';

  Future<void> _onCheckRequested(AuthCheckRequested event, Emitter<AuthState> emit) async {
    final user = _authRepository.currentUser;
    if (user == null) return emit(AuthUnauthenticated());
    try {
      await _enter(user.uid, emit, signingIn: false);
    } catch (e) {
      // The saved sign-in stays: with no connection it may well still be good.
      emit(AuthError(message: 'Could not check your account. ${friendlyError(e)}'));
    }
  }

  Future<void> _onLoginRequested(AuthLoginRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final credential = await _authRepository.signIn(event.email, event.password);
      await _enter(credential.user!.uid, emit, signingIn: true);
    } catch (e) {
      emit(AuthError(message: friendlyError(e)));
    }
  }

  /// Lets the account in if it is an active admin, and keeps watching it.
  Future<void> _enter(String uid, Emitter<AuthState> emit, {required bool signingIn}) async {
    final AdminModel? admin;
    try {
      admin = await _adminRepository.getAdmin(uid);
    } catch (e) {
      if (!_isRefusal(e)) rethrow;
      return _leave(emit, _refused);
    }
    if (admin == null) return _leave(emit, _notAdmin);
    if (!admin.active) return _leave(emit, _switchedOff);
    emit(_authenticated(admin));
    unawaited(_adminRepository.noteSignIn(admin, always: signingIn));
    unawaited(_account?.cancel());
    _account = _adminRepository.watchAdmin(uid).listen(
          (admin) => add(AuthAccountChanged(admin)),
          // Losing the connection is not losing the account.
          onError: (Object e) { if (_isRefusal(e)) add(const AuthAccountChanged(null)); },
        );
  }

  AuthAuthenticated _authenticated(AdminModel admin) =>
      AuthAuthenticated(userId: admin.id, role: admin.role, name: admin.fullName, email: admin.email);

  /// A super admin switching the account off takes effect at once, not at the
  /// next start of the app; a new name or role is picked up too.
  Future<void> _onAccountChanged(AuthAccountChanged event, Emitter<AuthState> emit) async {
    if (state is! AuthAuthenticated) return;
    final admin = event.admin;
    if (admin == null || !admin.active) return _leave(emit, _switchedOff);
    emit(_authenticated(admin));
  }

  Future<void> _leave(Emitter<AuthState> emit, String? message) async {
    // Not waited for: nothing may hold up signing out.
    unawaited(_account?.cancel());
    _account = null;
    await _authRepository.signOut();
    emit(message == null ? AuthUnauthenticated() : AuthError(message: message));
  }

  Future<void> _onLogoutRequested(AuthLogoutRequested event, Emitter<AuthState> emit) => _leave(emit, event.reason);

  @override
  Future<void> close() async {
    await _account?.cancel();
    return super.close();
  }
}
