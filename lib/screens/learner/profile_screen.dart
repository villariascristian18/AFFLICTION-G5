import 'package:flutter/material.dart';

import '../../models/user_profile.dart';
import '../../services/firebase_service.dart';
import '../../services/security_utils.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/personal_backup_dialog.dart';
import '../../widgets/smooth_transitions.dart';
import '../../widgets/subalingua_logo.dart';
import '../admin/admin_overview_screen.dart';
import '../auth/register_screen.dart';
import '../auth/sign_in_screen.dart';
import '../reviewer/reviewer_screen.dart';
import 'history_screen.dart';
import 'language_guide_screen.dart';
import 'learn_screen.dart';
import 'my_contributions_screen.dart';
import 'phrasebook_screen.dart';
import 'reports_screen.dart';
import 'saved_words_screen.dart';
import 'security_policy_screen.dart';
import 'security_report_screen.dart';
import 'settings_screen.dart';

class ProfileScreen extends StatefulWidget {
  final AppState appState;

  const ProfileScreen({super.key, required this.appState});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isEditingName = false;
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.appState.currentUser.name,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _toggleEditName() {
    setState(() {
      if (_isEditingName) {
        widget.appState.updateName(_nameController.text);
        _isEditingName = false;
      } else {
        _nameController.text = widget.appState.currentUser.name;
        _isEditingName = true;
      }
    });
  }

  Future<void> _showChangePasswordDialog() async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Change password'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentCtrl,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'Current password',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newCtrl,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'New password',
                    hintText: '8+ chars, upper, lower, digit, symbol',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'Confirm new password',
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final issue = SecurityUtils.validatePasswordStrength(
                  newCtrl.text,
                );
                if (issue != null) {
                  widget.appState.showToast(issue);
                  return;
                }
                if (newCtrl.text != confirmCtrl.text) {
                  widget.appState.showToast('New passwords do not match.');
                  return;
                }
                final ok = await widget.appState.changePassword(
                  currentPassword: currentCtrl.text,
                  newPassword: newCtrl.text,
                );
                if (ok && ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Update'),
            ),
          ],
        ),
      );
    } finally {
      currentCtrl.dispose();
      newCtrl.dispose();
      confirmCtrl.dispose();
    }
  }

  Future<void> _showDeleteAccountDialog() async {
    final passwordCtrl = TextEditingController();
    final needsPassword = FirebaseService.canChangePassword;
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Delete your account?'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'This removes your SubaLingua profile, saved words, translation history, notifications, and Gemini API key.',
                ),
                if (needsPassword) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: passwordCtrl,
                    obscureText: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      labelText: 'Confirm current password',
                    ),
                  ),
                ],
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
              style: FilledButton.styleFrom(backgroundColor: AppColors.alertRed),
              child: const Text('Delete account'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      final deleted = await widget.appState.deleteOwnAccount(
        currentPassword: needsPassword ? passwordCtrl.text : null,
      );
      if (deleted && mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/signin', (route) => false);
      }
    } finally {
      passwordCtrl.dispose();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final user = state.currentUser;
    final savedCount = state.savedLexiconEntries.length;
    final contribCount = state.myContributions.length;

    return Container(
      decoration: AppTheme.pageBackground(context),
      child: FadeSlideIn(
        duration: const Duration(milliseconds: 480),
        offsetY: 28,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 108),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Brand Bar + Profile Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const SubaLinguaLogo(size: 28),
                        const SizedBox(width: 8),
                        Text(
                          'SubaLingua',
                          style: TextStyle(
                            color: AppTheme.textPrimary(context),
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: AppTheme.frostedCardDecoration,
                      child: Row(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: const BoxDecoration(
                              color: AppColors.pastelLavenderCard,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              user.initial,
                              style: const TextStyle(
                                color: AppColors.darkInk,
                                fontSize: 28,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (!_isEditingName)
                                  Text(
                                    user.name,
                                    style: const TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 20,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  )
                                else
                                  Container(
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: AppColors.background,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: TextField(
                                      controller: _nameController,
                                      style: const TextStyle(
                                        color: AppColors.textPrimary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                      decoration: const InputDecoration(
                                        contentPadding: EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                const SizedBox(height: 3),
                                Text(
                                  user.email,
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.softLavenderSurface,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    state.isSignedIn
                                        ? user.role.displayName
                                        : 'Guest • ${user.role.displayName}',
                                    style: const TextStyle(
                                      color: AppColors.primaryPurple,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: _toggleEditName,
                            icon: Icon(
                              _isEditingName
                                  ? Icons.check_circle
                                  : Icons.edit_outlined,
                              color: AppColors.primaryPurple,
                            ),
                            tooltip: _isEditingName ? 'Save name' : 'Edit name',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 3 Stats Cards
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            value: '$savedCount',
                            label: 'SAVED',
                            color: AppColors.primaryPurple,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      SavedWordsScreen(appState: state),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatCard(
                            value: '$contribCount',
                            label: 'POSTS',
                            color: AppColors.terracotta,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      MyContributionsScreen(appState: state),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatCard(
                            value: '${state.studyStreak}d',
                            label: 'STREAK',
                            color: AppColors.verifiedGreen,
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => LearnScreen(appState: state),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Library & Study Menu
                    _MenuCard(
                      title: 'LIBRARY & LEARNING',
                      items: [
                        _MenuRow(
                          icon: Icons.bookmark_outline_rounded,
                          iconBg: AppColors.pastelPinkCard,
                          title: 'Saved Words',
                          subtitle: '$savedCount bookmarked Subanen words',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    SavedWordsScreen(appState: state),
                              ),
                            );
                          },
                        ),
                        _MenuRow(
                          icon: Icons.history_rounded,
                          iconBg: AppColors.pastelLavenderCard,
                          title: 'Translation History',
                          subtitle:
                              '${state.translationHistory.length} recent translations',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => HistoryScreen(appState: state),
                              ),
                            );
                          },
                        ),
                        _MenuRow(
                          icon: Icons.school_outlined,
                          iconBg: AppColors.pastelMintCard,
                          title: 'Flashcards & Quiz',
                          subtitle: 'Practice 10-card Subanen study decks',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => LearnScreen(appState: state),
                              ),
                            );
                          },
                        ),
                        _MenuRow(
                          icon: Icons.chat_bubble_outline_rounded,
                          iconBg: AppColors.pastelAmberCard,
                          title: 'Everyday Phrasebook',
                          subtitle: 'Common greetings, family & travel phrases',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    PhrasebookScreen(appState: state),
                              ),
                            );
                          },
                        ),
                        _MenuRow(
                          icon: Icons.assessment_outlined,
                          iconBg: AppColors.pastelLavenderCard,
                          title: 'Summary Reports',
                          subtitle: 'View & export learning and community metrics',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ReportsScreen(appState: state),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Community & App Menu
                    _MenuCard(
                      title: 'COMMUNITY & APP',
                      items: [
                        _MenuRow(
                          icon: Icons.volunteer_activism_outlined,
                          iconBg: AppColors.pastelLavenderCard,
                          title: 'My Contributions',
                          subtitle:
                              '$contribCount submitted words & review status',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    MyContributionsScreen(appState: state),
                              ),
                            );
                          },
                        ),
                        _MenuRow(
                          icon: Icons.public_rounded,
                          iconBg: AppColors.pastelMintCard,
                          title: 'Subanen Language Guide',
                          subtitle:
                              'SIL Central Subanen source & pronunciation',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const LanguageGuideScreen(),
                              ),
                            );
                          },
                        ),
                        _MenuRow(
                          icon: Icons.settings_outlined,
                          iconBg: AppColors.pastelAmberCard,
                          title: 'Settings',
                          subtitle: 'Gemini AI key, notifications & history',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SettingsScreen(appState: state),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    _MenuCard(
                      title: 'SECURITY, PRIVACY & BACKUP',
                      items: [
                        if (FirebaseService.canChangePassword)
                          _MenuRow(
                            icon: Icons.password_rounded,
                            iconBg: AppColors.pastelLavenderCard,
                            title: 'Change Password',
                            subtitle: 'Verify current password to set a new one',
                            onTap: _showChangePasswordDialog,
                          ),
                        _MenuRow(
                          icon: Icons.backup_outlined,
                          iconBg: AppColors.pastelMintCard,
                          title: 'Personal Backup & Restore',
                          subtitle: 'Export or restore saved words and history',
                          onTap: () => showPersonalBackupDialog(context, state),
                        ),
                        _MenuRow(
                          icon: Icons.shield_outlined,
                          iconBg: AppColors.pastelLavenderCard,
                          title: 'Security & Privacy Rules',
                          subtitle: 'Account rules, consent & data handling',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const SecurityPolicyScreen(),
                              ),
                            );
                          },
                        ),
                        _MenuRow(
                          icon: Icons.report_problem_outlined,
                          iconBg: AppColors.pastelPinkCard,
                          title: 'Report Security Incident',
                          subtitle: 'Flag unauthorized access or suspicious changes',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    SecurityReportScreen(appState: state),
                              ),
                            );
                          },
                        ),
                        if (state.isSignedIn &&
                            user.role != UserRole.admin) ...[
                          _MenuRow(
                            icon: Icons.badge_outlined,
                            iconBg: AppColors.pastelAmberCard,
                            title: user.requestedReviewer
                                ? 'Reviewer Role Requested'
                                : 'Request Reviewer Role',
                            subtitle: user.requestedReviewer
                                ? 'Pending administrator approval'
                                : 'Apply to verify Subanen community entries',
                            onTap: () => state.requestReviewerRole(),
                          ),
                          _MenuRow(
                            icon: Icons.delete_forever_outlined,
                            iconBg: AppColors.pastelPinkCard,
                            title: 'Delete My Account',
                            subtitle: 'Remove profile and personal records',
                            onTap: _showDeleteAccountDialog,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Role Workspaces (hidden unless signed in as Admin or Reviewer)
                    if (user.role == UserRole.admin ||
                        user.role == UserRole.reviewer) ...[
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: AppTheme.frostedCardDecoration,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ADMIN & REVIEWER WORKSPACES',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                                color: AppColors.textMuted,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              ReviewerScreen(appState: state),
                                        ),
                                      );
                                    },
                                    icon: const Icon(
                                      Icons.rate_review_outlined,
                                      size: 18,
                                    ),
                                    label: Text(
                                      'Review (${state.pendingCount})',
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.primaryPurple,
                                      side: const BorderSide(
                                        color: AppColors.pastelLavenderCard,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (user.role == UserRole.admin) ...[
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => AdminOverviewScreen(
                                              appState: state,
                                            ),
                                          ),
                                        );
                                      },
                                      icon: const Icon(
                                        Icons.admin_panel_settings_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Admin'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.terracotta,
                                        side: const BorderSide(
                                          color: AppColors.pastelAmberCard,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Sign In / Sign Up or Sign Out
                    if (!state.isSignedIn)
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: ElevatedButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          SignInScreen(appState: state),
                                    ),
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primaryPurple,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  elevation: 0,
                                ),
                                child: const Text(
                                  'Sign in',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: SizedBox(
                              height: 50,
                              child: OutlinedButton(
                                onPressed: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          RegisterScreen(appState: state),
                                    ),
                                  );
                                },
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                    color: AppColors.primaryPurple,
                                    width: 1.5,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                child: const Text(
                                  'Sign up',
                                  style: TextStyle(
                                    color: AppColors.primaryPurple,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      SizedBox(
                        height: 50,
                        child: ElevatedButton(
                          onPressed: () async {
                            await state.signOut();
                            if (!context.mounted) return;
                            Navigator.pushNamedAndRemoveUntil(
                              context,
                              '/signin',
                              (route) => false,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primaryPurple,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(999),
                            ),
                            elevation: 0,
                          ),
                          child: const Text(
                            'Sign out',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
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

class _StatCard extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _StatCard({
    required this.value,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.cardWhite.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  final String title;
  final List<_MenuRow> items;

  const _MenuCard({required this.title, required this.items});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardWhite.withValues(alpha: 0.74),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.16)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 6),
            for (int i = 0; i < items.length; i++) ...[
              items[i],
              if (i < items.length - 1)
                const Divider(color: AppColors.borderSubtle, height: 1),
            ],
          ],
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuRow({
    required this.icon,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
        child: Icon(icon, color: AppColors.darkInk, size: 19),
      ),
      title: Text(
        title,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: AppColors.textMuted,
      ),
      onTap: onTap,
    );
  }
}
