// ignore_for_file: subtype_of_sealed_class
import 'package:blood_donation_admin/repositories/transactions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

class _Transaction extends Fake implements Transaction {}

/// As in a browser: an error from inside is wrapped and loses its code. A null
/// commit succeeds, 'again' makes Firestore run the steps once more.
class _Firestore extends Fake implements FirebaseFirestore {
  List<Object?> commits = [];

  @override
  Future<T> runTransaction<T>(TransactionHandler<T> transactionHandler,
      {Duration timeout = const Duration(seconds: 30), int maxAttempts = 5}) async {
    while (true) {
      final T value;
      try {
        value = await transactionHandler(_Transaction());
      } catch (_) {
        throw Exception('Dart exception thrown from converted Future');
      }
      final commit = commits.removeAt(0);
      if (commit == 'again') continue;
      if (commit != null) throw commit;
      return value;
    }
  }
}

void main() {
  late _Firestore firestore;
  setUp(() => firestore = _Firestore());

  Matcher code(String c) => throwsA(isA<FirebaseException>().having((e) => e.code, 'code', c));
  FirebaseException failure(String c) => FirebaseException(plugin: 'cloud_firestore', code: c);

  test('a lost connection while reading keeps its code', () async {
    await expectLater(firestore.transact<int>((_) async => throw failure('unavailable')), code('unavailable'));
  });

  test("the app's own reason is kept", () async {
    await expectLater(firestore.transact<int>((_) async => throw const FormatException('Bag X is already used')),
        throwsA(isA<FormatException>()));
  });

  test('a refusal when saving is passed on as it is', () async {
    firestore.commits = [failure('permission-denied')];
    await expectLater(firestore.transact<int>((_) async => 1), code('permission-denied'));
  });

  test('when the steps run again, the last result counts', () async {
    firestore.commits = ['again', null];
    var runs = 0;
    expect(await firestore.transact<int>((_) async => ++runs), 2);
  });
}
