// ignore_for_file: subtype_of_sealed_class
import 'package:blood_donation_admin/repositories/transactions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

class _Ref extends Fake implements DocumentReference<Map<String, dynamic>> {
  @override
  final String path;
  _Ref(this.path);
}

class _Snap extends Fake implements DocumentSnapshot<Map<String, dynamic>> {}

/// As on Android: reading a document that does not exist a second time in the
/// same transaction fails as "aborted" (BUG-11).
class _AndroidTransaction extends Fake implements Transaction {
  final reads = <String>[];

  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(DocumentReference<T> ref) async {
    if (reads.contains(ref.path)) {
      throw FirebaseException(plugin: 'cloud_firestore', code: 'aborted', message: 'Document version changed between two reads.');
    }
    reads.add(ref.path);
    return _Snap() as DocumentSnapshot<T>;
  }
}

void main() {
  test('a document read twice in one transaction is fetched once', () async {
    final tx = _AndroidTransaction();
    final first = await tx.getOnce(_Ref('donorLimits/IC-1'));
    final second = await tx.getOnce(_Ref('donorLimits/IC-1'));
    expect(identical(first, second), isTrue);
    expect(tx.reads, ['donorLimits/IC-1']);
  });

  test('different documents are each read', () async {
    final tx = _AndroidTransaction();
    await tx.getOnce(_Ref('users/u1'));
    await tx.getOnce(_Ref('donorLimits/IC-1'));
    expect(tx.reads, ['users/u1', 'donorLimits/IC-1']);
  });

  test('a new attempt of the transaction reads afresh', () async {
    final first = _AndroidTransaction();
    final again = _AndroidTransaction();
    await first.getOnce(_Ref('donorLimits/IC-1'));
    await again.getOnce(_Ref('donorLimits/IC-1'));
    expect(again.reads, ['donorLimits/IC-1']);
  });
}
