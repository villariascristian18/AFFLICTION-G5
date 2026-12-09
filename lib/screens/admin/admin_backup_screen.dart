import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/backup_snapshot.dart';
import '../../services/firebase_service.dart';
import '../../services/security_utils.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

/// Manages system database backups and recovery in Firestore.
class AdminBackupScreen extends StatefulWidget {
  final AppState appState;

  const AdminBackupScreen({super.key, required this.appState});

  @override
  State<AdminBackupScreen> createState() => _AdminBackupScreenState();
}

class _AdminBackupScreenState extends State<AdminBackupScreen> {
  final _labelController = TextEditingController(text: 'Scheduled Snapshot');
  final _restoreJsonController = TextEditingController();
  List<SystemBackupRecord> _backups = const [];
  bool _isLoading = true;
  bool _isBusy = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadBackups();
  }

  @override
  void dispose() {
    _labelController.dispose();
    _restoreJsonController.dispose();
    super.dispose();
  }

  Future<void> _loadBackups() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final backups = await FirebaseService.fetchSystemBackups();
      if (!mounted) return;
      setState(() {
        _backups = backups;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      final isDenied =
          error is FirebaseException && error.code == 'permission-denied';
      setState(() {
        _isLoading = false;
        _loadError = isDenied
            ? 'Backup rules are not deployed to Firebase yet. Publish firestore.rules to store and load cloud snapshots.'
            : SecurityUtils.safeErrorMessage(
                error,
                fallback: 'Could not load backup snapshots.',
              );
      });
    }
  }

  Future<void> _createBackup() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final created = await FirebaseService.createSystemBackup(
        label: _labelController.text,
      );
      if (!mounted) return;
      widget.appState.showToast(
        'Backup "${created.label}" created (${created.communityCount} community, ${created.overridesCount} overrides).',
      );
      await _loadBackups();
    } catch (error) {
      if (!mounted) return;
      widget.appState.showToast(
        SecurityUtils.safeErrorMessage(
          error,
          fallback: 'Could not create backup.',
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _restoreBackup(String payloadJson, String sourceLabel) async {
    if (_isBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore database backup?'),
        content: Text(
          'This restores community entries and dictionary overrides from "$sourceLabel". Existing matching IDs will be overwritten.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isBusy = true);
    try {
      final counts = await FirebaseService.restoreSystemBackupFromJson(
        payloadJson,
      );
      await widget.appState.syncCommunityFromFirebase();
      await widget.appState.refreshDictionary();
      if (!mounted) return;
      widget.appState.showToast(
        'Restored ${counts['community']} community entries and ${counts['overrides']} overrides.',
      );
    } catch (error) {
      if (!mounted) return;
      widget.appState.showToast(
        SecurityUtils.safeErrorMessage(
          error,
          fallback: 'Backup restore failed.',
        ),
      );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Time unavailable';
    final local = date.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.year}-$month-$day $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.darkForest,
        foregroundColor: Colors.white,
        title: const Text(
          'Backup & Recovery',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh backups',
            onPressed: _isLoading ? null : _loadBackups,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Create Firestore Backup Snapshot',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _labelController,
                    decoration: const InputDecoration(
                      labelText: 'Backup label',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _isBusy ? null : _createBackup,
                    icon: const Icon(Icons.cloud_download_outlined),
                    label: Text(
                      _isBusy ? 'Processing...' : 'Create Backup Now',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Restore From Backup JSON',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _restoreJsonController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Paste exported backup JSON',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _isBusy
                        ? null
                        : () {
                            final text = _restoreJsonController.text.trim();
                            if (text.isEmpty) return;
                            _restoreBackup(text, 'Pasted JSON');
                          },
                    icon: const Icon(Icons.restore_rounded),
                    label: const Text('Restore From JSON'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Saved Snapshots',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            if (_isLoading)
              const Center(child: CircularProgressIndicator())
            else if (_loadError != null)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  _loadError!,
                  style: const TextStyle(color: AppColors.alertRed),
                ),
              )
            else if (_backups.isEmpty)
              const Text('No snapshots saved yet.')
            else
              ..._backups.map((backup) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.borderLight),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        backup.label,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${backup.communityCount} community • ${backup.overridesCount} overrides',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textBody,
                        ),
                      ),
                      Text(
                        '${backup.createdByEmail} • ${_formatDate(backup.createdAt)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          TextButton.icon(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: backup.payloadJson),
                              );
                              widget.appState.showToast(
                                'Backup JSON copied to clipboard.',
                              );
                            },
                            icon: const Icon(Icons.copy, size: 16),
                            label: const Text('Copy JSON'),
                          ),
                          TextButton.icon(
                            onPressed: _isBusy
                                ? null
                                : () => _restoreBackup(
                                    backup.payloadJson,
                                    backup.label,
                                  ),
                            icon: const Icon(Icons.restore, size: 16),
                            label: const Text('Restore'),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
