import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import 'auth_event.dart';
import 'auth_state.dart';

class AuthBloc extends Bloc<AuthEvent, AuthState> {
  final AuthRepository _authRepository;
  final UserRepository _userRepository;
  StreamSubscription? _authSubscription;

  AuthBloc({
    required AuthRepository authRepository,
    required UserRepository userRepository,
  })  : _authRepository = authRepository,
        _userRepository = userRepository,
        super(AuthInitial()) {
    on<AuthCheckRequested>(_onCheckRequested);
    on<AuthLoginRequested>(_onLoginRequested);
    on<AuthRegisterRequested>(_onRegisterRequested);
    on<AuthLogoutRequested>(_onLogoutRequested);
  }

  Future<void> _onCheckRequested(AuthCheckRequested event, Emitter<AuthState> emit) async {
    final user = _authRepository.currentUser;
    if (user != null) {
      emit(AuthAuthenticated(userId: user.uid));
    } else {
      emit(AuthUnauthenticated());
    }
  }

  Future<void> _onLoginRequested(AuthLoginRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final credential = await _authRepository.signIn(event.email, event.password);
      emit(AuthAuthenticated(userId: credential.user!.uid));
    } catch (e) {
      emit(AuthError(message: e.toString()));
    }
  }

  Future<void> _onRegisterRequested(AuthRegisterRequested event, Emitter<AuthState> emit) async {
    emit(AuthLoading());
    try {
      final credential = await _authRepository.register(event.email, event.password);
      final userId = credential.user!.uid;
      final user = UserModel.registering(
        id: userId,
        fullName: event.fullName,
        idType: event.idType,
        icPassport: event.icPassport,
        passportCountry: event.passportCountry,
        privacyConsentVersion: event.privacyConsentVersion,
        language: event.language,
      );
      try {
        await _userRepository.createUser(user);
      } on IdentityTakenException {
        // Give the email back: the login was made for an account that cannot exist.
        await credential.user!.delete();
        rethrow;
      }
      // A checked address is one the donor can reset a forgotten password with.
      try {
        await _authRepository.sendEmailVerification();
      } catch (e) {
        // Not fatal: the account still works, but the reason must be visible.
        debugPrint('Auth: could not send the verification email: $e');
      }
      emit(AuthAuthenticated(userId: userId));
    } catch (e) {
      emit(AuthError(message: e.toString()));
    }
  }

  Future<void> _onLogoutRequested(AuthLogoutRequested event, Emitter<AuthState> emit) async {
    await _authRepository.signOut();
    emit(AuthUnauthenticated());
  }

  @override
  Future<void> close() {
    _authSubscription?.cancel();
    return super.close();
  }
}
