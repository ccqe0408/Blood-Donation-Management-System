import 'package:equatable/equatable.dart';

abstract class AuthState extends Equatable {
  const AuthState();
  @override
  List<Object?> get props => [];
}
class AuthInitial extends AuthState {}
class AuthLoading extends AuthState {}
class AuthAuthenticated extends AuthState {
  final String userId;
  /// admin, super_admin or staff.
  final String role;
  final String name;
  final String email;
  const AuthAuthenticated({required this.userId, this.role = 'admin', this.name = '', this.email = ''});

  bool get isSuperAdmin => role == 'super_admin';

  /// Staff work on site only: no figures, no blood collection, and of the
  /// donation records those they entered.
  bool get isStaff => role == 'staff';

  /// A donation record or a deferral is corrected or cancelled by whoever
  /// recorded it, or by a super admin.
  bool canChange(String recordedBy) => isSuperAdmin || recordedBy == userId;

  @override
  List<Object?> get props => [userId, role, name, email];
}
class AuthUnauthenticated extends AuthState {}
class AuthError extends AuthState {
  final String message;
  const AuthError({required this.message});
  @override
  List<Object?> get props => [message];
}
