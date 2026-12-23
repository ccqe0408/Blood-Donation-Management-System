import 'package:equatable/equatable.dart';

abstract class AuthEvent extends Equatable {
  const AuthEvent();
  @override
  List<Object?> get props => [];
}

class AuthCheckRequested extends AuthEvent {}

class AuthLoginRequested extends AuthEvent {
  final String email;
  final String password;
  const AuthLoginRequested({required this.email, required this.password});
  @override
  List<Object?> get props => [email, password];
}

class AuthRegisterRequested extends AuthEvent {
  final String email;
  final String password;
  final String fullName;
  final String idType;
  final String icPassport;
  final String? passportCountry;
  /// The privacy notice version the donor agreed to while registering.
  final String? privacyConsentVersion;
  /// The language the donor registered in, which the account keeps.
  final String language;
  const AuthRegisterRequested({
    required this.email,
    required this.password,
    required this.fullName,
    this.idType = 'ic',
    required this.icPassport,
    this.passportCountry,
    this.privacyConsentVersion,
    this.language = 'en',
  });
  @override
  List<Object?> get props => [email, password, fullName, idType, icPassport, passportCountry, language];
}

class AuthLogoutRequested extends AuthEvent {}
