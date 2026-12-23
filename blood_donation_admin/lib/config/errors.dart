import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';

/// What went wrong, in words staff can act on, instead of an error such as
/// "[cloud_firestore/permission-denied] The caller does not have permission".
String friendlyError(Object error) {
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'invalid-credential' || 'wrong-password' || 'user-not-found' || 'invalid-email' => 'Wrong email or password.',
      'too-many-requests' => 'Too many tries. Wait a few minutes and try again.',
      'network-request-failed' => 'No internet connection. Check the connection and try again.',
      'user-disabled' => 'This admin account has been switched off. Ask a super admin.',
      _ => error.message ?? 'Could not sign in. Try again.',
    };
  }
  if (error is TimeoutException) return 'No connection to the server. Check the internet connection and try again.';
  // Several reads at once: say what went wrong with the first that failed.
  if (error is ParallelWaitError) {
    final first = switch (error.errors) {
      (final Object? a, final Object? b) => [a, b].whereType<AsyncError>().firstOrNull?.error,
      (final Object? a, final Object? b, final Object? c) => [a, b, c].whereType<AsyncError>().firstOrNull?.error,
      (final Object? a, final Object? b, final Object? c, final Object? d) => [a, b, c, d].whereType<AsyncError>().firstOrNull?.error,
      _ => null,
    };
    return first == null ? 'Something went wrong. Try again.' : friendlyError(first);
  }
  if (error is FirebaseException) {
    return switch (error.code) {
      'permission-denied' => 'You are not allowed to do this. Your admin account may have been switched off, '
          'or the app needs updating.',
      'unavailable' || 'deadline-exceeded' => 'No connection to the server. Check the internet connection and try again.',
      'not-found' => 'This record no longer exists. It may have been removed on another device.',
      'aborted' || 'failed-precondition' => 'Someone else changed this at the same time. Try again.',
      _ => 'Something went wrong (${error.code}). Try again.',
    };
  }
  // The app's own errors are already worded for staff.
  final text = error.toString();
  return text.startsWith('Exception: ') ? text.substring('Exception: '.length) : text;
}
