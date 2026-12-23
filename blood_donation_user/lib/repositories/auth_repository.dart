import 'package:firebase_auth/firebase_auth.dart';

class AuthRepository {
  final FirebaseAuth _auth;

  AuthRepository({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  User? get currentUser => _auth.currentUser;

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<UserCredential> signIn(String email, String password) {
    return _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<UserCredential> register(String email, String password) {
    return _auth.createUserWithEmailAndPassword(email: email, password: password);
  }

  /// True while the signed-in account has not opened the link in Firebase's
  /// verification email.
  bool get needsEmailVerification => !(_auth.currentUser?.emailVerified ?? true);

  Future<void> sendEmailVerification() async => _auth.currentUser?.sendEmailVerification();

  /// Asks Firebase again, after the donor says they opened the link.
  Future<bool> checkEmailVerified() async {
    await _auth.currentUser?.reload();
    return _auth.currentUser?.emailVerified ?? true;
  }

  Future<void> signOut() => _auth.signOut();

  Future<void> resetPassword(String email) {
    return _auth.sendPasswordResetEmail(email: email);
  }


  Future<void> reauthenticate(String password) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) {
      throw FirebaseAuthException(code: 'no-user', message: 'No signed-in user.');
    }
    final credential = EmailAuthProvider.credential(email: user.email!, password: password);
    await user.reauthenticateWithCredential(credential);
  }

  Future<void> updatePassword(String password) async {
    final user = _auth.currentUser;
    if (user == null) throw FirebaseAuthException(code: 'no-user', message: 'No signed-in user.');
    await user.updatePassword(password);
  }

  /// Sends a link to [email]; the account moves to it only once the donor
  /// opens that link, so a mistyped address cannot lock them out.
  Future<void> requestEmailChange(String email) async {
    final user = _auth.currentUser;
    if (user == null) throw FirebaseAuthException(code: 'no-user', message: 'No signed-in user.');
    await user.verifyBeforeUpdateEmail(email);
  }

  /// How far this phone's clock is from the server's: positive when the phone
  /// is ahead. Read from the time stamped on a fresh sign-in token.
  Future<Duration?> clockError() async {
    final user = _auth.currentUser;
    if (user == null) return null;
    final before = DateTime.now();
    final issued = (await user.getIdTokenResult(true)).issuedAtTime;
    final after = DateTime.now();
    if (issued == null) return null;
    // The stamp was made somewhere between asking and hearing back.
    return before.add(after.difference(before) ~/ 2).difference(issued);
  }

  Future<void> deleteCurrentUser() async {
    final user = _auth.currentUser;
    if (user == null) throw FirebaseAuthException(code: 'no-user', message: 'No signed-in user.');
    await user.delete();
  }
}
