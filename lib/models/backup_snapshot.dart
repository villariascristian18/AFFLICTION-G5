import 'package:cloud_firestore/cloud_firestore.dart';

class SystemBackupRecord {
  final String id;
  final String label;
  final String createdByEmail;
  final int communityCount;
  final int overridesCount;
  final DateTime? createdAt;
  final String payloadJson;

  const SystemBackupRecord({
    required this.id,
    required this.label,
    required this.createdByEmail,
    required this.communityCount,
    required this.overridesCount,
    required this.createdAt,
    required this.payloadJson,
  });

  factory SystemBackupRecord.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final timestamp = data['createdAt'];
    return SystemBackupRecord(
      id: doc.id,
      label: (data['label'] as String?) ?? 'System Snapshot',
      createdByEmail: (data['createdByEmail'] as String?) ?? '',
      communityCount: (data['communityCount'] as num?)?.toInt() ?? 0,
      overridesCount: (data['overridesCount'] as num?)?.toInt() ?? 0,
      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
      payloadJson: (data['payloadJson'] as String?) ?? '{}',
    );
  }
}
