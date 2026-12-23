import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

class AppNotificationModel extends Equatable {
  final String id;
  final String title;
  final String body;
  final String titleMs;
  final String bodyMs;
  final String type;
  final String? relatedId;
  final String priority;
  final List<String>? targetBloodTypes;
  final DateTime createdAt;
  final bool read;

  /// Sent by mistake and taken back by the blood bank, with why; shown greyed
  /// out, pointing at the notice that corrects it.
  final bool withdrawn;
  final String? withdrawReason;
  final String? correctionId;

  /// On a correction: the notice it corrects.
  final String? correctionOf;

  const AppNotificationModel({required this.id, required this.title, required this.body, required this.titleMs, required this.bodyMs, required this.type, this.relatedId, required this.priority, this.targetBloodTypes, required this.createdAt, this.read = false, this.withdrawn = false, this.withdrawReason, this.correctionId, this.correctionOf});

  String localizedTitle(String locale) => locale == 'ms' ? titleMs : title;
  String localizedBody(String locale) => locale == 'ms' ? bodyMs : body;

  factory AppNotificationModel.fromFirestore(DocumentSnapshot notifDoc, DocumentSnapshot? userNotifDoc) {
    final data = notifDoc.data() as Map<String, dynamic>;
    final userData = userNotifDoc?.data() as Map<String, dynamic>?;
    return AppNotificationModel(id: notifDoc.id, title: data['title'] ?? '', body: data['body'] ?? '', titleMs: data['titleMs'] ?? data['title'] ?? '', bodyMs: data['bodyMs'] ?? data['body'] ?? '', type: data['type'] ?? '', relatedId: data['relatedId'], priority: data['priority'] ?? 'normal', targetBloodTypes: (data['targetBloodTypes'] as List<dynamic>?)?.map((e) => e.toString()).toList(), createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(), read: userData?['read'] ?? false, withdrawn: data['withdrawn'] == true, withdrawReason: data['withdrawReason'], correctionId: data['correctionId'], correctionOf: data['correctionOf']);
  }

  @override
  List<Object?> get props => [id, title, body, type, relatedId, priority, targetBloodTypes, createdAt, read, withdrawn, withdrawReason, correctionId, correctionOf];
}
