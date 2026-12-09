import 'package:cloud_firestore/cloud_firestore.dart';

enum SecurityReportStatus { open, reviewing, resolved, dismissed }

extension SecurityReportStatusLabel on SecurityReportStatus {
  String get label => switch (this) {
    SecurityReportStatus.open => 'Open',
    SecurityReportStatus.reviewing => 'Reviewing',
    SecurityReportStatus.resolved => 'Resolved',
    SecurityReportStatus.dismissed => 'Dismissed',
  };
}

class SecurityReport {
  final String id;
  final String category;
  final String description;
  final String targetReference;
  final String reporterUid;
  final String reporterEmail;
  final SecurityReportStatus status;
  final String resolutionNotes;
  final DateTime? createdAt;

  const SecurityReport({
    required this.id,
    required this.category,
    required this.description,
    required this.targetReference,
    required this.reporterUid,
    required this.reporterEmail,
    required this.status,
    required this.resolutionNotes,
    required this.createdAt,
  });

  factory SecurityReport.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final rawStatus = data['status'] as String?;
    final status = SecurityReportStatus.values.firstWhere(
      (value) => value.name == rawStatus,
      orElse: () => SecurityReportStatus.open,
    );
    final timestamp = data['createdAt'];
    return SecurityReport(
      id: doc.id,
      category: (data['category'] as String?) ?? 'Unauthorized access',
      description: (data['description'] as String?) ?? '',
      targetReference: (data['targetReference'] as String?) ?? '',
      reporterUid: (data['reporterUid'] as String?) ?? '',
      reporterEmail: (data['reporterEmail'] as String?) ?? '',
      status: status,
      resolutionNotes: (data['resolutionNotes'] as String?) ?? '',
      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
    );
  }
}

class SecurityActivityEvent {
  final String id;
  final String action;
  final String details;
  final String actorEmail;
  final String actorUid;
  final String severity; // 'info', 'warning', 'alert'
  final DateTime? createdAt;

  const SecurityActivityEvent({
    required this.id,
    required this.action,
    required this.details,
    required this.actorEmail,
    required this.actorUid,
    required this.severity,
    required this.createdAt,
  });

  factory SecurityActivityEvent.fromDocument(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    final timestamp = data['createdAt'];
    return SecurityActivityEvent(
      id: doc.id,
      action: (data['action'] as String?) ?? 'Activity',
      details: (data['details'] as String?) ?? '',
      actorEmail: (data['actorEmail'] as String?) ?? '',
      actorUid: (data['actorUid'] as String?) ?? '',
      severity: (data['severity'] as String?) ?? 'info',
      createdAt: timestamp is Timestamp ? timestamp.toDate() : null,
    );
  }
}
