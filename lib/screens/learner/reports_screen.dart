import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/lexicon_entry.dart';
import '../../models/managed_user_account.dart';
import '../../models/security_report.dart';
import '../../models/user_profile.dart';
import '../../services/firebase_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

/// Generates summary reports for learners and administrators.
class ReportsScreen extends StatefulWidget {
  final AppState appState;

  const ReportsScreen({super.key, required this.appState});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool _loadingAdminData = false;
  List<ManagedUserAccount> _users = const [];
  List<SecurityReport> _reports = const [];
  int _auditCount = 0;

  @override
  void initState() {
    super.initState();
    if (widget.appState.currentUser.role == UserRole.admin &&
        FirebaseService.hasSignedInUser) {
      _loadAdminMetrics();
    }
  }

  Future<void> _loadAdminMetrics() async {
    setState(() => _loadingAdminData = true);
    try {
      _users = await FirebaseService.fetchManagedUsers();
    } catch (_) {}
    try {
      _reports = await FirebaseService.fetchSecurityReports();
    } catch (_) {}
    try {
      final audit = await FirebaseService.fetchAdminAuditLog(limit: 100);
      _auditCount = audit.length;
    } catch (_) {}
    if (mounted) setState(() => _loadingAdminData = false);
  }

  String _buildTextReport() {
    final state = widget.appState;
    final user = state.currentUser;
    final myContribs = state.myContributions;
    final myVerified = myContribs
        .where((e) => e.status == EntryStatus.verified)
        .length;
    final myPending = myContribs
        .where((e) => e.status == EntryStatus.pending)
        .length;
    final myRejected = myContribs
        .where((e) => e.status == EntryStatus.rejected)
        .length;

    final buffer = StringBuffer()
      ..writeln('SubaLingua System Summary Report')
      ..writeln('Generated: ${DateTime.now().toLocal()}')
      ..writeln('Account: ${user.name} (${user.email})')
      ..writeln('Role: ${user.role.displayName}')
      ..writeln('')
      ..writeln('--- Personal Activity ---')
      ..writeln('Study Streak: ${state.studyStreak} days')
      ..writeln('Words Learned Today: ${state.wordsLearnedToday}')
      ..writeln('Saved Words: ${state.savedLexiconEntries.length}')
      ..writeln('Translation History: ${state.translationHistory.length}')
      ..writeln(
        'My Contributions: ${myContribs.length} '
        '(Verified: $myVerified, Pending: $myPending, Returned: $myRejected)',
      )
      ..writeln('')
      ..writeln('--- Dictionary & Community ---')
      ..writeln('Total Dictionary Entries: ${state.lexicon.length}')
      ..writeln('Verified Community Posts: ${state.communityPosts.length}')
      ..writeln('Pending Review Queue: ${state.pendingCount}')
      ..writeln('Correction Proposals Pending: ${state.correctionPendingCount}');

    if (user.role == UserRole.admin) {
      final activeUsers = _users
          .where((u) => u.status == ManagedAccountStatus.active)
          .length;
      final openReports = _reports
          .where((r) => r.status == SecurityReportStatus.open)
          .length;
      buffer
        ..writeln('')
        ..writeln('--- Administration ---')
        ..writeln('Total Users: ${_users.length} (Active: $activeUsers)')
        ..writeln('Open Security Reports: $openReports / ${_reports.length}')
        ..writeln('Recent Audit Records: $_auditCount');
    }
    return buffer.toString();
  }

  String _buildCsvReport() {
    final state = widget.appState;
    final rows = <List<String>>[
      ['Metric', 'Value'],
      ['Account', state.currentUser.email],
      ['Role', state.currentUser.role.displayName],
      ['Study Streak (days)', '${state.studyStreak}'],
      ['Words Learned Today', '${state.wordsLearnedToday}'],
      ['Saved Words', '${state.savedLexiconEntries.length}'],
      ['Translation History', '${state.translationHistory.length}'],
      ['My Contributions', '${state.myContributions.length}'],
      ['Total Dictionary Words', '${state.lexicon.length}'],
      ['Verified Community Entries', '${state.communityPosts.length}'],
      ['Pending Review Entries', '${state.pendingCount}'],
    ];
    if (state.currentUser.role == UserRole.admin) {
      rows.addAll([
        ['Managed Users', '${_users.length}'],
        ['Security Reports', '${_reports.length}'],
        ['Audit Records', '$_auditCount'],
      ]);
    }
    return rows.map((r) => r.map(_escapeCsv).join(',')).join('\n');
  }

  String _escapeCsv(String value) {
    final escaped = value.replaceAll('"', '""');
    return '"$escaped"';
  }

  Future<void> _copyReport(String content, String label) async {
    await Clipboard.setData(ClipboardData(text: content));
    widget.appState.showToast('$label copied to clipboard.');
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final user = state.currentUser;
    final myContribs = state.myContributions;
    final myVerified = myContribs
        .where((e) => e.status == EntryStatus.verified)
        .length;
    final myPending = myContribs
        .where((e) => e.status == EntryStatus.pending)
        .length;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Container(
        decoration: AppTheme.pageBackground(context),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppTheme.glassFill(context, opacity: 0.85),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppTheme.glassBorder(context),
                          ),
                        ),
                        child: Icon(
                          Icons.arrow_back,
                          color: AppTheme.textPrimary(context),
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Summary Reports',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                  children: [
                    _ReportCard(
                      title: 'PERSONAL ACTIVITY SUMMARY',
                      rows: [
                        _MetricRow('Account', user.email),
                        _MetricRow('Assigned Role', user.role.displayName),
                        _MetricRow('Study Streak', '${state.studyStreak} days'),
                        _MetricRow(
                          'Words Learned Today',
                          '${state.wordsLearnedToday}',
                        ),
                        _MetricRow(
                          'Saved Words',
                          '${state.savedLexiconEntries.length}',
                        ),
                        _MetricRow(
                          'Translation History',
                          '${state.translationHistory.length}',
                        ),
                        _MetricRow(
                          'My Contributions',
                          '${myContribs.length} ($myVerified verified, $myPending pending)',
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _ReportCard(
                      title: 'DICTIONARY & COMMUNITY SUMMARY',
                      rows: [
                        _MetricRow(
                          'Dictionary Total',
                          '${state.lexicon.length} entries',
                        ),
                        _MetricRow(
                          'Verified Community Entries',
                          '${state.communityPosts.length}',
                        ),
                        _MetricRow(
                          'Pending Review Queue',
                          '${state.pendingCount}',
                        ),
                        _MetricRow(
                          'Pending Corrections',
                          '${state.correctionPendingCount}',
                        ),
                      ],
                    ),
                    if (user.role == UserRole.admin) ...[
                      const SizedBox(height: 14),
                      _ReportCard(
                        title: 'ADMINISTRATION SUMMARY',
                        rows: _loadingAdminData
                            ? [const _MetricRow('Status', 'Loading metrics...')]
                            : [
                                _MetricRow(
                                  'Total Managed Accounts',
                                  '${_users.length}',
                                ),
                                _MetricRow(
                                  'Active Accounts',
                                  '${_users.where((u) => u.status == ManagedAccountStatus.active).length}',
                                ),
                                _MetricRow(
                                  'Open Security Reports',
                                  '${_reports.where((r) => r.status == SecurityReportStatus.open).length} of ${_reports.length}',
                                ),
                                _MetricRow(
                                  'Audit Log Entries',
                                  '$_auditCount',
                                ),
                              ],
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _copyReport(
                              _buildTextReport(),
                              'Summary report',
                            ),
                            icon: const Icon(Icons.copy_rounded, size: 18),
                            label: const Text('Copy Text Report'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.primaryPurple,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                _copyReport(_buildCsvReport(), 'CSV report'),
                            icon: const Icon(
                              Icons.table_chart_outlined,
                              size: 18,
                            ),
                            label: const Text('Copy CSV'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(999),
                              ),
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
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final String title;
  final List<Widget> rows;

  const _ReportCard({required this.title, required this.rows});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.glassFill(context, opacity: 0.86),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.glassBorder(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: AppTheme.textMuted(context),
            ),
          ),
          const SizedBox(height: 10),
          ...rows,
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  final String label;
  final String value;

  const _MetricRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                color: AppTheme.textBody(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
