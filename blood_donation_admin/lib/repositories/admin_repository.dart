import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'audit_log.dart';
import 'server_reads.dart';

class AdminModel {
  final String id;
  final String fullName;
  final String email;
  final String role;
  final String? createdBy;
  final DateTime createdAt;
  final bool active;
  final DateTime? lastLoginAt;

  AdminModel({required this.id, required this.fullName, required this.email, required this.role, this.createdBy, required this.createdAt, this.active = true, this.lastLoginAt});

  factory AdminModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return AdminModel(id: doc.id, fullName: data['fullName'] ?? '', email: data['email'] ?? '', role: data['role'] ?? 'admin', createdBy: data['createdBy'], createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(), active: data['active'] ?? true, lastLoginAt: (data['lastLoginAt'] as Timestamp?)?.toDate());
  }

  bool get isSuperAdmin => role == 'super_admin';
  bool get isStaff => role == 'staff';
}

class AdminRepository {
  final FirebaseFirestore _firestore;

  AdminRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<AdminModel?> getAdmin(String adminId) async {
    final doc = await _firestore.collection('admins').doc(adminId).get();
    if (!doc.exists) return null;
    return AdminModel.fromFirestore(doc);
  }

  final _names = <String, Future<String>>{};

  /// An admin's name for showing beside what they did, read once.
  Future<String> nameOf(String adminId) => _names[adminId] ??= _readName(adminId);

  Future<String> _readName(String adminId) async {
    try {
      final name = (await getAdmin(adminId))?.fullName ?? '';
      return name.isEmpty ? 'an admin' : name;
    } catch (_) {
      _names.remove(adminId); // asked again next time
      return 'an admin';
    }
  }

  /// The admin's own account, live: null once it no longer exists.
  Stream<AdminModel?> watchAdmin(String adminId) =>
      _firestore.collection('admins').doc(adminId).watch().map((d) => d == null ? null : AdminModel.fromFirestore(d));

  /// Records that [admin] used the app, so the web console does not list
  /// someone who works only in the app as unused. Never throws.
  Future<void> noteSignIn(AdminModel admin, {bool always = false}) async {
    final last = admin.lastLoginAt;
    if (!always && last != null && DateTime.now().difference(last) < const Duration(hours: 12)) return;
    try {
      await _firestore.collection('admins').doc(admin.id).update({'lastLoginAt': FieldValue.serverTimestamp()});
    } catch (e) {
      debugPrint('Could not record the sign-in: $e');
    }
  }

  /// Notes in the activity log that the admin changed their own password, as
  /// the web console does. Never throws: the password is changed by then.
  Future<void> notePasswordChanged(String adminId, String name) => AuditLog.passwordChanged(_firestore, adminId: adminId, name: name);

  Future<void> resetAdminPassword(String email) {
    return FirebaseAuth.instance.sendPasswordResetEmail(email: email);
  }
}
