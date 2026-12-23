import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore could only be asked, not reached. Worded for staff.
class NoConnectionException implements Exception {
  const NoConnectionException();
  @override
  String toString() => 'No connection to the server. Check the internet connection and try again.';
}

// Reads for decisions made on site (is this donor deferred? already here?).
// They go to the server or fail: the phone's saved copy may be hours old, and
// offline it answers "nothing found" for a donor who does exist.
const _wait = Duration(seconds: 12);
Never _tooSlow() => throw const NoConnectionException();

extension FreshQuery on Query<Map<String, dynamic>> {
  Future<QuerySnapshot<Map<String, dynamic>>> getFresh() =>
      get(const GetOptions(source: Source.server)).timeout(_wait, onTimeout: _tooSlow);
}

extension FreshDocument on DocumentReference<Map<String, dynamic>> {
  Future<DocumentSnapshot<Map<String, dynamic>>> getFresh() =>
      get(const GetOptions(source: Source.server)).timeout(_wait, onTimeout: _tooSlow);

  /// Live updates of a document, null once the server says it does not exist.
  /// Offline, a document the phone has never seen is an error, not "deleted".
  Stream<DocumentSnapshot<Map<String, dynamic>>?> watch() => snapshots().map((d) {
        if (d.exists) return d;
        if (d.metadata.isFromCache) throw const NoConnectionException();
        return null;
      });
}
