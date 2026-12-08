enum ManagedAccountStatus { active, suspended, banned, deleted }

extension ManagedAccountStatusLabel on ManagedAccountStatus {
  String get label => switch (this) {
    ManagedAccountStatus.active => 'Active',
    ManagedAccountStatus.suspended => 'Suspended',
    ManagedAccountStatus.banned => 'Banned',
    ManagedAccountStatus.deleted => 'Deleted',
  };

  bool get blocksAccess => this != ManagedAccountStatus.active;

  bool get requiresReason =>
      this == ManagedAccountStatus.suspended ||
      this == ManagedAccountStatus.banned;
}

class ManagedUserAccount {
  final String uid;
  final String name;
  final String email;
  final String role;
  final int entriesCount;
  final ManagedAccountStatus status;
  final String statusReason;

  const ManagedUserAccount({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    required this.entriesCount,
    required this.status,
    required this.statusReason,
  });

  factory ManagedUserAccount.fromMap(String uid, Map<String, dynamic> data) {
    final rawStatus = data['accountStatus'];
    final status = ManagedAccountStatus.values.firstWhere(
      (value) => value.name == rawStatus,
      orElse: () => ManagedAccountStatus.active,
    );
    final rawEntriesCount = data['entriesCount'];
    final rawName = data['name'];
    final rawEmail = data['email'];
    final rawRole = data['role'];
    final rawReason = data['accountStatusReason'];

    return ManagedUserAccount(
      uid: uid,
      name: rawName is String && rawName.trim().isNotEmpty
          ? rawName.trim()
          : 'Unnamed user',
      email: rawEmail is String ? rawEmail : '',
      role: rawRole is String ? rawRole : 'learner',
      entriesCount: rawEntriesCount is num ? rawEntriesCount.toInt() : 0,
      status: status,
      statusReason: rawReason is String ? rawReason : '',
    );
  }
}

class AccountRestrictionException implements Exception {
  final ManagedAccountStatus status;
  final String reason;

  const AccountRestrictionException({
    required this.status,
    required this.reason,
  });

  String get message {
    final label = status.label.toLowerCase();
    final detail = reason.trim().isEmpty
        ? 'No reason was provided. Contact the app administrator.'
        : reason.trim();
    return 'Your account has been $label. Reason: $detail';
  }

  @override
  String toString() => message;
}

class DeletedAccountException implements Exception {
  const DeletedAccountException();

  String get message =>
      'This account was deleted. Create a new profile with the same email and password.';

  @override
  String toString() => message;
}
