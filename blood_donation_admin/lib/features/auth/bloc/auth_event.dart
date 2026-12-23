import 'package:equatable/equatable.dart';
import '../../../repositories/admin_repository.dart';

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
class AuthLogoutRequested extends AuthEvent {
  /// Why the app signed the admin out by itself, shown on the sign-in screen.
  final String? reason;
  const AuthLogoutRequested({this.reason});
  @override
  List<Object?> get props => [reason];
}
/// The signed-in admin's account changed on the server: null when it is gone
/// or may no longer be read.
class AuthAccountChanged extends AuthEvent {
  final AdminModel? admin;
  const AuthAccountChanged(this.admin);
  @override
  List<Object?> get props => [admin];
}
