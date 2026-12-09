import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/admin_audit_record.dart';
import '../../models/lexicon_entry.dart';
import '../../services/firebase_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/subalingua_logo.dart';
import '../../data/dictionary_loader.dart';
import '../../models/user_profile.dart';
import '../learner/reports_screen.dart';
import '../reviewer/reviewer_screen.dart';
import 'admin_add_word_screen.dart';
import 'admin_backup_screen.dart';
import 'admin_dictionary_screen.dart';
import 'admin_users_screen.dart';
import 'admin_recordings_screen.dart';
import 'admin_audit_screen.dart';

class AdminOverviewScreen extends StatefulWidget {
  final AppState appState;

  const AdminOverviewScreen({super.key, required this.appState});

  @override
  State<AdminOverviewScreen> createState() => _AdminOverviewScreenState();
}

class _AdminOverviewScreenState extends State<AdminOverviewScreen> {
  bool _isUploadingDictionary = false;
  int _uploadedDictionaryEntries = 0;
  int _dictionaryEntryCount = 0;
  List<LexiconEntry> _communityEntries = const [];
  List<AdminAuditRecord> _recentAuditRecords = const [];
  bool _isLoadingActivity = true;
  String? _activityError;
  String? _auditError;

  @override
  void initState() {
    super.initState();
    _loadAdminActivity();
  }

  Future<void> _loadAdminActivity() async {
    setState(() {
      _isLoadingActivity = true;
      _activityError = null;
      _auditError = null;
    });
    try {
      final entries = await FirebaseService.fetchCommunityEntries();
      if (!mounted) return;
      setState(() => _communityEntries = entries);
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(
        () => _activityError =
            error.message ?? 'Could not load community submissions.',
      );
    }

    try {
      final records = await FirebaseService.fetchAdminAuditLog(limit: 3);
      if (!mounted) return;
      setState(() => _recentAuditRecords = records);
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(
        () => _auditError = error.message ?? 'Could not load admin activity.',
      );
    }
    if (mounted) setState(() => _isLoadingActivity = false);
  }

  List<_WeekActivity> _weeklyActivity() {
    final today = DateTime.now();
    final currentWeekStart = DateTime(
      today.year,
      today.month,
      today.day,
    ).subtract(Duration(days: today.weekday - 1));
    final firstWeekStart = currentWeekStart.subtract(
      const Duration(days: 7 * 7),
    );
    return List.generate(8, (index) {
      final start = firstWeekStart.add(Duration(days: index * 7));
      final end = start.add(const Duration(days: 7));
      final entries = _communityEntries.where(
        (entry) =>
            !entry.submittedAt.isBefore(start) &&
            entry.submittedAt.isBefore(end),
      );
      return _WeekActivity(
        label: 'W${index + 1}',
        submitted: entries.length,
        verified: entries
            .where((entry) => entry.status == EntryStatus.verified)
            .length,
      );
    });
  }

  String _formatAuditDate(DateTime? date) {
    if (date == null) return 'Time unavailable';
    final local = date.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.year}-$month-$day $hour:$minute';
  }

  Future<void> _uploadBundledDictionary() async {
    if (_isUploadingDictionary) return;
    setState(() => _isUploadingDictionary = true);
    try {
      final entries = await DictionaryLoader.loadEntries();
      if (!mounted) return;
      final shouldUpload = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Upload dictionary to Firebase?'),
          content: Text(
            'This will write ${entries.length} bundled dictionary words to '
            'Firestore. Existing records with the same IDs will be updated.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Upload'),
            ),
          ],
        ),
      );
      if (!mounted || shouldUpload != true) return;

      setState(() {
        _dictionaryEntryCount = entries.length;
        _uploadedDictionaryEntries = 0;
      });
      final uploaded = await widget.appState.uploadDictionaryToFirebase(
        entries,
        onProgress: (completed, total) {
          if (!mounted) return;
          setState(() {
            _uploadedDictionaryEntries = completed;
            _dictionaryEntryCount = total;
          });
        },
      );
      if (mounted && uploaded != null) {
        widget.appState.showToast(
          'Uploaded $uploaded dictionary words to Firebase.',
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingDictionary = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.darkForest,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SubaLinguaLogo(size: 32),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Admin Console',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sync Firebase',
            icon: const Icon(Icons.cloud_sync_outlined),
            onPressed: () async {
              await state.syncCommunityFromFirebase();
              await _loadAdminActivity();
              state.showToast(
                state.communitySyncError ??
                    'Synced community data with Firebase.',
              );
            },
          ),
          IconButton(
            tooltip: 'Add Verified Word',
            icon: const Icon(Icons.add_circle_outline_rounded),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => AdminAddWordScreen(appState: state),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Mobile App',
            icon: const Icon(Icons.phone_android),
            onPressed: () => Navigator.pushReplacementNamed(context, '/'),
          ),
        ],
      ),
      drawer: _buildDrawer(state),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Admin Quick Actions: Add Verified Word & Review Pending Queue
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => AdminAddWordScreen(appState: state),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add Word'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ReviewerScreen(appState: state),
                          ),
                        );
                      },
                      icon: const Icon(Icons.rate_review_outlined, size: 18),
                      label: Text('Verify (${state.pendingCount})'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryPurple,
                        backgroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.primaryPurple),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (state.currentUser.role == UserRole.admin) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => AdminDictionaryScreen(appState: state),
                      ),
                    );
                  },
                  icon: const Icon(Icons.manage_search_outlined),
                  label: const Text('Manage approved words'),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ReportsScreen(appState: state),
                            ),
                          );
                        },
                        icon: const Icon(Icons.assessment_outlined, size: 18),
                        label: const Text('Reports'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AdminBackupScreen(appState: state),
                            ),
                          );
                        },
                        icon: const Icon(Icons.backup_outlined, size: 18),
                        label: const Text('Backup'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _isUploadingDictionary
                      ? null
                      : _uploadBundledDictionary,
                  icon: _isUploadingDictionary
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.cloud_upload_outlined),
                  label: Text(
                    _isUploadingDictionary
                        ? 'Uploading $_uploadedDictionaryEntries/$_dictionaryEntryCount words'
                        : 'Upload bundled dictionary to Firebase',
                  ),
                ),
                if (_isUploadingDictionary) ...[
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: _dictionaryEntryCount == 0
                        ? null
                        : _uploadedDictionaryEntries / _dictionaryEntryCount,
                  ),
                ],
              ],
              const SizedBox(height: 14),

              // 5 Overview Stat Cards
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _buildStatTile(
                    'Dictionary',
                    '${state.lexicon.length}',
                    AppColors.textPrimary,
                  ),
                  _buildStatTile(
                    'Verified (recent 500)',
                    _isLoadingActivity
                        ? '…'
                        : _activityError != null
                        ? '—'
                        : '${_communityEntries.where((entry) => entry.status == EntryStatus.verified).length}',
                    AppColors.verifiedGreen,
                  ),
                  _buildStatTile(
                    'Pending (recent 500)',
                    _isLoadingActivity
                        ? '…'
                        : _activityError != null
                        ? '—'
                        : '${_communityEntries.where((entry) => entry.status == EntryStatus.pending).length}',
                    AppColors.terracotta,
                  ),
                  _buildStatTile(
                    'Firebase',
                    FirebaseService.isAvailable ? 'Synced' : 'Local',
                    AppColors.primaryGreen,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              _buildWeeklyChart(),
              const SizedBox(height: 16),

              // Role Permissions Table Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderLight, width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Role permissions matrix',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columnSpacing: 20,
                        headingRowHeight: 36,
                        dataRowMinHeight: 38,
                        dataRowMaxHeight: 38,
                        columns: const [
                          DataColumn(
                            label: Text(
                              'Permission',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'Learner',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'Contrib.',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'Reviewer',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                          DataColumn(
                            label: Text(
                              'Admin',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                        rows: const [
                          DataRow(
                            cells: [
                              DataCell(Text('Search & translate')),
                              DataCell(
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: AppColors.verifiedGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: AppColors.verifiedGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: AppColors.verifiedGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: AppColors.verifiedGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          DataRow(
                            cells: [
                              DataCell(Text('Contribute entries')),
                              DataCell(
                                Text(
                                  '–',
                                  style: TextStyle(color: AppColors.textMuted),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: AppColors.verifiedGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: AppColors.verifiedGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: AppColors.verifiedGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          DataRow(
                            cells: [
                              DataCell(Text('Record audio')),
                              DataCell(
                                Text(
                                  '–',
                                  style: TextStyle(color: AppColors.textMuted),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: AppColors.verifiedGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: AppColors.verifiedGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: AppColors.verifiedGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          DataRow(
                            cells: [
                              DataCell(Text('Verify entries')),
                              DataCell(
                                Text(
                                  '–',
                                  style: TextStyle(color: AppColors.textMuted),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '–',
                                  style: TextStyle(color: AppColors.textMuted),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: AppColors.verifiedGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: AppColors.verifiedGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          DataRow(
                            cells: [
                              DataCell(Text('Manage users & consent')),
                              DataCell(
                                Text(
                                  '–',
                                  style: TextStyle(color: AppColors.textMuted),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '–',
                                  style: TextStyle(color: AppColors.textMuted),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '–',
                                  style: TextStyle(color: AppColors.textMuted),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '✓',
                                  style: TextStyle(
                                    color: AppColors.verifiedGreen,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Recent Audit Log Preview Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderLight, width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text(
                          'Recent activity audit',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const AdminAuditScreen(),
                              ),
                            );
                          },
                          child: const Text('View all'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_isLoadingActivity)
                      const Center(child: CircularProgressIndicator())
                    else if (_auditError != null)
                      Text(
                        'Could not load recent activity: $_auditError',
                        style: const TextStyle(color: AppColors.textMuted),
                      )
                    else if (_recentAuditRecords.isEmpty)
                      const Text(
                        'No admin activity has been recorded yet.',
                        style: TextStyle(color: AppColors.textMuted),
                      )
                    else
                      ..._recentAuditRecords.map((record) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: AppColors.primaryGreen,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${record.action}: ${record.item}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      'By ${record.adminEmail} • '
                                      '${_formatAuditDate(record.createdAt)}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWeeklyChart() {
    final weeks = _weeklyActivity();
    final maxSubmitted = weeks.fold<int>(
      0,
      (maximum, week) => week.submitted > maximum ? week.submitted : maximum,
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Submissions per week',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    color: const Color(0xFFA9CDB8),
                  ),
                  const SizedBox(width: 4),
                  const Text('Submitted', style: TextStyle(fontSize: 12)),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    color: AppColors.primaryGreen,
                  ),
                  const SizedBox(width: 4),
                  const Text('Verified', style: TextStyle(fontSize: 12)),
                ],
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'This chart uses at most the 500 newest community entries; totals may not represent all activity.',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 20),
          if (_isLoadingActivity)
            const SizedBox(
              height: 160,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_activityError != null)
            SizedBox(
              height: 160,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Could not load submissions: $_activityError',
                      textAlign: TextAlign.center,
                    ),
                    TextButton(
                      onPressed: _loadAdminActivity,
                      child: const Text('Try again'),
                    ),
                  ],
                ),
              ),
            )
          else if (_communityEntries.isEmpty)
            const SizedBox(
              height: 160,
              child: Center(child: Text('No community submissions yet.')),
            )
          else
            SizedBox(
              height: 160,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: weeks.map((week) {
                  final submittedHeight = maxSubmitted == 0
                      ? 0.0
                      : week.submitted / maxSubmitted * 130;
                  final verifiedHeight = maxSubmitted == 0
                      ? 0.0
                      : week.verified / maxSubmitted * 130;
                  return Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              width: 10,
                              height: submittedHeight,
                              decoration: const BoxDecoration(
                                color: Color(0xFFA9CDB8),
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(3),
                                ),
                              ),
                            ),
                            const SizedBox(width: 3),
                            Container(
                              width: 10,
                              height: verifiedHeight,
                              decoration: const BoxDecoration(
                                color: AppColors.primaryGreen,
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(3),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          week.label,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStatTile(String label, String value, Color color) {
    return Container(
      width: 160,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderLight, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer(AppState state) {
    return Drawer(
      backgroundColor: AppColors.darkForest,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.terracotta,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'S',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Admin Console',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(color: Color(0xFF2E5A47)),
            ListTile(
              leading: const Icon(
                Icons.dashboard_outlined,
                color: Colors.white,
              ),
              title: const Text(
                'Overview',
                style: TextStyle(color: Colors.white),
              ),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.people_outline, color: Colors.white70),
              title: const Text(
                'Users & roles',
                style: TextStyle(color: Colors.white70),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AdminUsersScreen(appState: state),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.mic_none_outlined,
                color: Colors.white70,
              ),
              title: const Text(
                'Recordings & consent',
                style: TextStyle(color: Colors.white70),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AdminRecordingsScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.history, color: Colors.white70),
              title: const Text(
                'Audit & security',
                style: TextStyle(color: Colors.white70),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const AdminAuditScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(
                Icons.assessment_outlined,
                color: Colors.white70,
              ),
              title: const Text(
                'Summary reports',
                style: TextStyle(color: Colors.white70),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ReportsScreen(appState: state),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.backup_outlined, color: Colors.white70),
              title: const Text(
                'Backup & recovery',
                style: TextStyle(color: Colors.white70),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AdminBackupScreen(appState: state),
                  ),
                );
              },
            ),
            const Spacer(),
            const Divider(color: Color(0xFF2E5A47)),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.white70),
              title: const Text(
                'Sign out',
                style: TextStyle(color: Colors.white70),
              ),
              onTap: () async {
                await state.signOut();
                if (!mounted) return;
                Navigator.pushNamedAndRemoveUntil(
                  context,
                  '/signin',
                  (route) => false,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekActivity {
  final String label;
  final int submitted;
  final int verified;

  const _WeekActivity({
    required this.label,
    required this.submitted,
    required this.verified,
  });
}
