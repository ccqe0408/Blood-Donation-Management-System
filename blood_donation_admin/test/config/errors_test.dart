import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:blood_donation_admin/config/errors.dart';
import 'package:blood_donation_admin/repositories/repositories.dart';

void main() {
  test('says what a Firestore error means for staff', () {
    expect(friendlyError(FirebaseException(plugin: 'cloud_firestore', code: 'unavailable')),
        startsWith('No connection to the server'));
    expect(friendlyError(FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied')),
        startsWith('You are not allowed to do this'));
  });

  test('says what a sign-in error means', () {
    expect(friendlyError(FirebaseAuthException(code: 'invalid-credential')), 'Wrong email or password.');
  });

  test('keeps the app\'s own messages as they are', () {
    expect(friendlyError(const DonationException('Nothing was changed.')), 'Nothing was changed.');
    expect(friendlyError(Exception('Event is full')), 'Event is full');
  });
}
