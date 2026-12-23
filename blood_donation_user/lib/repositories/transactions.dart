import 'package:cloud_firestore/cloud_firestore.dart';

extension Transact on FirebaseFirestore {
  /// [runTransaction], keeping the reason when a step inside it fails. In a
  /// browser that error comes out as a wrapped JavaScript one without its code,
  /// so a lost connection would read as "try again" instead of "no connection".
  Future<T> transact<T>(Future<T> Function(Transaction tx) handler) async {
    Object? reason;
    StackTrace? at;
    try {
      return await runTransaction<T>((tx) async {
        // Firestore runs this again when someone else changed the same data.
        reason = null;
        try {
          return await handler(tx);
        } catch (e, st) {
          reason = e;
          at = st;
          rethrow;
        }
      });
    } catch (_) {
      if (reason != null) Error.throwWithStackTrace(reason!, at!);
      rethrow;
    }
  }
}
