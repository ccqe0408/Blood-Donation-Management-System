import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/models.dart';

/// The blood bank's phone, email and office hours, kept in the web console.
class ContactRepository {
  final FirebaseFirestore _firestore;
  ContactRepository({FirebaseFirestore? firestore}) : _firestore = firestore ?? FirebaseFirestore.instance;

  Stream<BloodBankContact> contactStream() => _firestore
      .collection('settings')
      .doc('contact')
      .snapshots()
      .map((doc) => BloodBankContact.fromMap(doc.data()));
}
