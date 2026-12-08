import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/managed_user_account.dart';
import '../../services/firebase_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

class AdminUsersScreen extends StatefulWidget {
  final AppState appState;

  const AdminUsersScreen({super.key, required this.appState});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  List<ManagedUserAccount> _users = const [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUsers();
  }

  Future<void> _loadUsers() async {
    if (mounted) setState(() => _isLoading = true);
    try {
      final users = await FirebaseService.fetchManagedUsers();
      if (!mounted) return;
      setState(() {
        _users = users;
        _isLoading = false;
      });
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      _showMessage(
        'Could not load Firebase accounts: ${error.message ?? error.code}',
      );
    }
  }

  Future<void> _changeStatus(
    ManagedUserAccount account,
    ManagedAccountStatus status,
  ) async {
    var reason = status.requiresReason ? account.statusReason : '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${status.label} account?'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                status == ManagedAccountStatus.deleted
                    ? 'This signs the user out without showing a restriction overlay. They can create a fresh SubaLingua profile with the same email and existing password; their Firebase sign-in record is retained.'
                    : status == ManagedAccountStatus.active
                    ? 'This restores access to the account.'
                    : 'This account will be signed out and blocked from using the app.',
              ),
              if (status.requiresReason) ...[
                const SizedBox(height: 14),
                TextFormField(
                  initialValue: reason,
                  onChanged: (value) => reason = value,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Reason shown to the user',
                    alignLabelWithHint: true,
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              status == ManagedAccountStatus.deleted ? 'Delete' : status.label,
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    reason = reason.trim();
    if (status.requiresReason && reason.isEmpty) {
      _showMessage('Enter a reason so the user knows why access is blocked.');
      return;
    }

    try {
      await FirebaseService.setManagedUserStatus(
        uid: account.uid,
        status: status,
        reason: reason,
      );
      if (!mounted) return;
      _showMessage('${account.name} is now ${status.label.toLowerCase()}.');
      await _loadUsers();
    } on FirebaseException catch (error) {
      if (!mounted) return;
      _showMessage('Could not update account: ${error.message ?? error.code}');
    } on ArgumentError catch (error) {
      if (!mounted) return;
      _showMessage('Could not update account: ${error.message}');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Color _statusColor(ManagedAccountStatus status) => switch (status) {
    ManagedAccountStatus.active => AppColors.verifiedGreen,
    ManagedAccountStatus.suspended => AppColors.terracotta,
    ManagedAccountStatus.banned => AppColors.alertRed,
    ManagedAccountStatus.deleted => AppColors.textMuted,
  };

  @override
  Widget build(BuildContext context) {
    final currentUid = FirebaseService.currentUserUid;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.darkForest,
        foregroundColor: Colors.white,
        title: const Text(
          'Users & accounts',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh accounts',
            onPressed: _isLoading ? null : _loadUsers,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _users.isEmpty
            ? const Center(child: Text('No Firebase accounts found.'))
            : RefreshIndicator(
                onRefresh: _loadUsers,
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _users.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final user = _users[index];
                    final isPrimaryAdmin =
                        user.email.trim().toLowerCase() ==
                        FirebaseService.adminEmail;
                    final canManage = !isPrimaryAdmin && user.uid != currentUid;
                    final statusColor = _statusColor(user.status);

                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.borderLight),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: AppColors.terracotta,
                            foregroundColor: Colors.white,
                            child: Text(
                              user.name.isEmpty ? 'U' : user.name[0],
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user.name,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  user.email,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${user.role} • ${user.entriesCount} entries',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textBody,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  user.status.label,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                                if (user.status.blocksAccess &&
                                    user.statusReason.isNotEmpty)
                                  Text(
                                    user.statusReason,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (canManage)
                            PopupMenuButton<ManagedAccountStatus>(
                              tooltip: 'Manage account',
                              onSelected: (status) =>
                                  _changeStatus(user, status),
                              itemBuilder: (context) => ManagedAccountStatus
                                  .values
                                  .where((status) => status != user.status)
                                  .map(
                                    (
                                      status,
                                    ) => PopupMenuItem<ManagedAccountStatus>(
                                      value: status,
                                      child: Text(
                                        status == ManagedAccountStatus.deleted
                                            ? 'Delete account'
                                            : status ==
                                                  ManagedAccountStatus.active
                                            ? 'Restore access'
                                            : status.label,
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ),
      ),
    );
  }
}
