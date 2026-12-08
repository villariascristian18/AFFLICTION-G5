import 'package:cloud_firestore/cloud_firestore.dart';

class AdminAuditRecord {
  final String id;
  final String action;
  final String item;
  final String adminEmail;
  final String targetId;
  final DateTime? createdAt;

  const AdminAuditRecord({
    required this.id,
    required this.action,
    required this.item,
    required this.adminEmail,
    required this.targetId,
    required this.createdAt,
  });

  factory AdminAuditRecord.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data();
    final timestamp = data['createdAt'];
    return AdminAuditRecord(
      id: document.id,
      action: data['action'] is String
          ? data['action'] as String
          : 'Admin action',
      item: data['item'] is String ? data['item'] as String : '',
      adminEmail: data['adminEmail'] is String
          ? data['adminEmail'] as String
          : '',
      targetId: data['targetId'] is String ? data['targetId'] as String : '',
      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
    );
  }
}
