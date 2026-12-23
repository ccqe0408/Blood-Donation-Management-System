import 'package:cloud_firestore/cloud_firestore.dart';

final _readsByTransaction = Expando<Map<String, Future<DocumentSnapshot<Map<String, dynamic>>>>>();

extension ReadOnce on Transaction {
  /// Reads [ref] once in this transaction; later reads get the same snapshot.
  /// On Android, reading a document that does not exist a second time in one
  /// transaction fails as "aborted" (BUG-11), so steps that share a document
  /// read it through here. Each attempt of a transaction is a new [Transaction].
  Future<DocumentSnapshot<Map<String, dynamic>>> getOnce(DocumentReference<Map<String, dynamic>> ref) =>
      (_readsByTransaction[this] ??= {}).putIfAbsent(ref.path, () => get(ref));
}

extension Transact on FirebaseFirestore {
  /// [runTransaction], keeping the reason when a step inside it fails. In a
  /// browser an exception thrown inside a transaction comes out as a wrapped
  /// JavaScript error: staff would not read "Bag X is already used", and a
  /// lost connection would lose its code and read as "try again".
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
