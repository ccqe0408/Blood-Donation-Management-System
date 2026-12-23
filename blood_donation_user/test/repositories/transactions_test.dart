// ignore_for_file: subtype_of_sealed_class
import 'package:blood_donation_user/repositories/transactions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _Firestore extends Mock implements FirebaseFirestore {}

class _Transaction extends Mock implements Transaction {}

void main() {
  late _Firestore firestore;
  late List<Object?> commits;

  setUp(() {
    firestore = _Firestore();
    // As in a browser: an error from inside is wrapped and loses its code. A
    // null commit succeeds, 'again' makes Firestore run the steps once more.
    when(() => firestore.runTransaction<int>(any())).thenAnswer((inv) async {
      final handler = inv.positionalArguments.first as Future<int> Function(Transaction);
      while (true) {
        final int value;
        try {
          value = await handler(_Transaction());
        } catch (_) {
          throw Exception('Dart exception thrown from converted Future');
        }
        final commit = commits.removeAt(0);
        if (commit == 'again') continue;
        if (commit != null) throw commit;
        return value;
      }
    });
  });

  Matcher code(String c) => throwsA(isA<FirebaseException>().having((e) => e.code, 'code', c));
  FirebaseException failure(String c) => FirebaseException(plugin: 'cloud_firestore', code: c);

  test('a lost connection while reading keeps its code', () async {
    commits = [];
    await expectLater(firestore.transact<int>((_) async => throw failure('unavailable')), code('unavailable'));
  });

  test('a refusal when saving is passed on as it is', () async {
    commits = [failure('permission-denied')];
    await expectLater(firestore.transact<int>((_) async => 1), code('permission-denied'));
  });

  test('when the steps run again, the last result counts', () async {
    commits = ['again', null];
    var runs = 0;
    expect(await firestore.transact<int>((_) async => ++runs), 2);
  });
}
