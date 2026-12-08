import 'package:flutter/material.dart';

import '../../services/firebase_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/subalingua_logo.dart';
import '../../data/sample_data.dart';
import '../reviewer/reviewer_screen.dart';
import 'admin_add_word_screen.dart';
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
  final List<Map<String, dynamic>> _weeksData = [
    {'label': 'W1', 'submitted': 0.35, 'verified': 0.25},
    {'label': 'W2', 'submitted': 0.45, 'verified': 0.35},
    {'label': 'W3', 'submitted': 0.40, 'verified': 0.38},
    {'label': 'W4', 'submitted': 0.55, 'verified': 0.45},
    {'label': 'W5', 'submitted': 0.65, 'verified': 0.55},
    {'label': 'W6', 'submitted': 0.75, 'verified': 0.60},
    {'label': 'W7', 'submitted': 0.85, 'verified': 0.70},
    {'label': 'W8', 'submitted': 0.95, 'verified': 0.82},
  ];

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
          children: [
            const SubaLinguaLogo(size: 32),
            const SizedBox(width: 10),
            const Text(
              'Admin Console',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Publish starter entries and sync Firebase',
            icon: const Icon(Icons.cloud_sync_outlined),
            onPressed: () async {
              await state.publishInitialCommunityData();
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
                    'Verified posts',
                    '${state.communityPosts.length}',
                    AppColors.verifiedGreen,
                  ),
                  _buildStatTile(
                    'Pending review',
                    '${state.pendingCount}',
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

              // Weekly Submissions Bar Chart Card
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                          children: [
                            Container(
                              width: 12,
                              height: 12,
                              color: const Color(0xFFA9CDB8),
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              'Submitted',
                              style: TextStyle(fontSize: 12),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              width: 12,
                              height: 12,
                              color: AppColors.primaryGreen,
                            ),
                            const SizedBox(width: 4),
                            const Text(
                              'Verified',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Chart visual
                    SizedBox(
                      height: 160,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: _weeksData.map((w) {
                          final subH = (w['submitted'] as double) * 130;
                          final verH = (w['verified'] as double) * 130;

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
                                      height: subH,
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
                                      height: verH,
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
                                  w['label'] as String,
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
              ),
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
                                builder: (context) =>
                                    AdminAuditScreen(appState: state),
                              ),
                            );
                          },
                          child: const Text('View all'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...SampleData.adminAuditLog.take(3).map((log) {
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
                                    '${log['action']}: ${log['item']}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    'By ${log['user']} • ${log['time']}',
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
                    builder: (context) =>
                        AdminRecordingsScreen(appState: state),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.history, color: Colors.white70),
              title: const Text(
                'Audit log',
                style: TextStyle(color: Colors.white70),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AdminAuditScreen(appState: state),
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
              onTap: () {
                state.signOut();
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
