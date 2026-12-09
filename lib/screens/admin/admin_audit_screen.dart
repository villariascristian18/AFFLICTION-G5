import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/admin_audit_record.dart';
import '../../models/security_report.dart';
import '../../services/firebase_service.dart';
import '../../services/security_utils.dart';
import '../../theme/app_theme.dart';

class AdminAuditScreen extends StatefulWidget {
  const AdminAuditScreen({super.key});

  @override
  State<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends State<AdminAuditScreen> {
  final _searchController = TextEditingController();
  List<AdminAuditRecord> _records = const [];
  List<SecurityActivityEvent> _securityEvents = const [];
  List<SecurityReport> _reports = const [];
  bool _isLoading = true;
  String? _errorMessage;
  String? _activityTabError;
  String? _reportsTabError;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _activityTabError = null;
      _reportsTabError = null;
    });

    try {
      final audit = await FirebaseService.fetchAdminAuditLog();
      if (!mounted) return;
      _records = audit;
    } on FirebaseException catch (error) {
      if (!mounted) return;
      _errorMessage = SecurityUtils.safeErrorMessage(
        error,
        fallback: 'Could not load admin audit records.',
      );
    }

    try {
      final events = await FirebaseService.fetchSecurityActivity();
      if (!mounted) return;
      _securityEvents = events;
    } on FirebaseException catch (error) {
      if (!mounted) return;
      _activityTabError = error.code == 'permission-denied'
          ? 'Security activity rules are not deployed to Firebase yet. Publish firestore.rules to enable this tab.'
          : SecurityUtils.safeErrorMessage(
              error,
              fallback: 'Could not load security activity.',
            );
    }

    try {
      final reports = await FirebaseService.fetchSecurityReports();
      if (!mounted) return;
      _reports = reports;
    } on FirebaseException catch (error) {
      if (!mounted) return;
      _reportsTabError = error.code == 'permission-denied'
          ? 'Security report rules are not deployed to Firebase yet. Publish firestore.rules to enable this tab.'
          : SecurityUtils.safeErrorMessage(
              error,
              fallback: 'Could not load security incident reports.',
            );
    }

    if (mounted) setState(() => _isLoading = false);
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

  Future<void> _updateReport(SecurityReport report) async {
    var selectedStatus = report.status;
    final notesCtrl = TextEditingController(text: report.resolutionNotes);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDialogState) => AlertDialog(
            title: const Text('Review Security Report'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    report.category,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(report.description),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<SecurityReportStatus>(
                    initialValue: selectedStatus,
                    items: SecurityReportStatus.values
                        .map(
                          (s) =>
                              DropdownMenuItem(value: s, child: Text(s.label)),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => selectedStatus = value);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Resolution notes',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      );
      if (confirmed != true || !mounted) return;
      await FirebaseService.updateSecurityReportStatus(
        reportId: report.id,
        status: selectedStatus,
        resolutionNotes: notesCtrl.text,
      );
      await _loadAll();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            SecurityUtils.safeErrorMessage(
              error,
              fallback: 'Could not update security report.',
            ),
          ),
        ),
      );
    } finally {
      notesCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final filteredAudit = q.isEmpty
        ? _records
        : _records
              .where(
                (r) =>
                    r.action.toLowerCase().contains(q) ||
                    r.item.toLowerCase().contains(q) ||
                    r.adminEmail.toLowerCase().contains(q),
              )
              .toList();
    final filteredEvents = q.isEmpty
        ? _securityEvents
        : _securityEvents
              .where(
                (e) =>
                    e.action.toLowerCase().contains(q) ||
                    e.details.toLowerCase().contains(q) ||
                    e.actorEmail.toLowerCase().contains(q),
              )
              .toList();
    final filteredReports = q.isEmpty
        ? _reports
        : _reports
              .where(
                (r) =>
                    r.category.toLowerCase().contains(q) ||
                    r.description.toLowerCase().contains(q) ||
                    r.reporterEmail.toLowerCase().contains(q),
              )
              .toList();

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.darkForest,
          foregroundColor: Colors.white,
          title: const Text(
            'Audit & Security',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh logs',
              onPressed: _isLoading ? null : _loadAll,
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: AppColors.neonCyan,
            tabs: [
              Tab(text: 'Admin Audit'),
              Tab(text: 'Activity'),
              Tab(text: 'Incidents'),
            ],
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    hintText: 'Filter logs, emails, or incidents...',
                    prefixIcon: Icon(Icons.search),
                    filled: true,
                    fillColor: Colors.white,
                  ),
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_errorMessage!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: _loadAll,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Try again'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : TabBarView(
                        children: [
                          _buildAuditTab(filteredAudit),
                          _buildActivityTab(filteredEvents),
                          _buildReportsTab(filteredReports),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAuditTab(List<AdminAuditRecord> records) {
    if (records.isEmpty) {
      return const Center(child: Text('No matching audit records.'));
    }
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: records.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final record = records[index];
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderLight, width: 1.5),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: AppColors.lightForest,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.history,
                    color: AppColors.primaryGreen,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.action,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (record.item.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          record.item,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textBody,
                          ),
                        ),
                      ],
                      const SizedBox(height: 2),
                      Text(
                        '${record.adminEmail} • ${_formatDate(record.createdAt)}',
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
        },
      ),
    );
  }

  Widget _buildActivityTab(List<SecurityActivityEvent> events) {
    if (_activityTabError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_activityTabError!, textAlign: TextAlign.center),
        ),
      );
    }
    if (events.isEmpty) {
      return const Center(child: Text('No security activity logged yet.'));
    }
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: events.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final event = events[index];
          final color = switch (event.severity) {
            'alert' => AppColors.alertRed,
            'warning' => AppColors.terracotta,
            _ => AppColors.primaryPurple,
          };
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: Row(
              children: [
                Icon(Icons.shield_outlined, color: color),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.action,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      if (event.details.isNotEmpty)
                        Text(
                          event.details,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textBody,
                          ),
                        ),
                      Text(
                        '${event.actorEmail} • ${_formatDate(event.createdAt)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildReportsTab(List<SecurityReport> reports) {
    if (_reportsTabError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_reportsTabError!, textAlign: TextAlign.center),
        ),
      );
    }
    if (reports.isEmpty) {
      return const Center(child: Text('No security incident reports.'));
    }
    return RefreshIndicator(
      onRefresh: _loadAll,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: reports.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final report = reports[index];
          final statusColor = switch (report.status) {
            SecurityReportStatus.open => AppColors.alertRed,
            SecurityReportStatus.reviewing => AppColors.terracotta,
            SecurityReportStatus.resolved => AppColors.verifiedGreen,
            SecurityReportStatus.dismissed => AppColors.textMuted,
          };
          return InkWell(
            onTap: () => _updateReport(report),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          report.category,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      Text(
                        report.status.label,
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    report.description,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textBody,
                    ),
                  ),
                  if (report.targetReference.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Reference: ${report.targetReference}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    'Reported by ${report.reporterEmail} • ${_formatDate(report.createdAt)}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
