import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';
import 'audit_log.dart';
import 'server_reads.dart';

class UserRepository {
  final FirebaseFirestore _firestore;
  UserRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _users => _firestore.collection('users');

  /// How long a name in a list may be reused before it is read again.
  static const _keep = Duration(minutes: 10);
  final _listed = <String, ({DateTime at, Future<UserModel?> user})>{};

  /// The donor as stored on the server now; for anything staff decide on.
  Future<UserModel?> getUserById(String userId) async {
    final doc = await _users.doc(userId).getFresh();
    return doc.exists ? UserModel.fromFirestore(doc) : null;
  }

  /// The donor for showing in a list: read once and reused for a few minutes,
  /// so scrolling does not read the same donor over and over.
  Future<UserModel?> listedUser(String userId) {
    if (userId.isEmpty) return Future.value(null);
    final known = _listed[userId];
    if (known != null && DateTime.now().difference(known.at) < _keep) return known.user;
    final user = _users.doc(userId).get().then((d) => d.exists ? UserModel.fromFirestore(d) : null);
    _listed[userId] = (at: DateTime.now(), user: user);
    // A failed read is tried again next time.
    user.then((_) {}, onError: (Object _) { _listed.remove(userId); });
    return user;
  }

  /// Forgets the donors seen, when an admin signs out of a shared phone.
  void forget() => _listed.clear();

  /// Donors with this Blood No, IC or passport number, typed however staff
  /// read it off the card. Usually one, but an old Blood No can belong to two
  /// people and two countries can issue the same passport number, so staff
  /// must be able to choose.
  Future<List<UserModel>> findDonors(String query) async {
    final bloodNo = DonorIdentity.bloodNoQuery(query);
    final byBloodNo = bloodNo == null ? const <UserModel>[] : await _matching('bloodNo', bloodNo);
    return byBloodNo.isNotEmpty ? byBloodNo : await _matching('icPassport', DonorIdentity.idQuery(query));
  }

  Future<List<UserModel>> _matching(String field, String value) async {
    if (value.isEmpty) return const [];
    final s = await _users.where(field, isEqualTo: value).limit(10).getFresh();
    return s.docs.map(UserModel.fromFirestore).toList();
  }

  /// Logs that staff looked at the donor's full IC or passport number.
  Future<void> noteIdViewed(UserModel donor, String adminId) => AuditLog.viewedId(_firestore, actorId: adminId, donor: donor);
}
