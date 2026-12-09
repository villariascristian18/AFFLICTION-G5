import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Displays SubaLingua security, privacy, and user responsibility guidelines.
class SecurityPolicyScreen extends StatelessWidget {
  const SecurityPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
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
                        'Security & Privacy Rules',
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
                  children: const [
                    _PolicyCard(
                      icon: Icons.lock_outline_rounded,
                      title: 'Account Credentials',
                      body:
                          'Use a unique password with at least 8 characters, including uppercase, lowercase, numbers, and symbols. Never share your password or Gemini API key with other users.',
                    ),
                    SizedBox(height: 12),
                    _PolicyCard(
                      icon: Icons.admin_panel_settings_outlined,
                      title: 'Role Boundaries & Access',
                      body:
                          'Learner, Contributor, Reviewer, and Admin roles restrict access to approved functions. Administrators update or revoke permissions when your role changes or ends.',
                    ),
                    SizedBox(height: 12),
                    _PolicyCard(
                      icon: Icons.verified_user_outlined,
                      title: 'Community Contributions & Consent',
                      body:
                          'Submitted Subanen words and voice recordings require speaker consent and administrator verification before public display. Exclude private personal data from entries and AI prompts.',
                    ),
                    SizedBox(height: 12),
                    _PolicyCard(
                      icon: Icons.backup_outlined,
                      title: 'Data Storage, Backups & Recovery',
                      body:
                          'Your saved words, translation history, and notifications sync to your private account record. You can export and restore personal backups from Profile or Settings.',
                    ),
                    SizedBox(height: 12),
                    _PolicyCard(
                      icon: Icons.report_problem_outlined,
                      title: 'Reporting Security Incidents',
                      body:
                          'Sign out on shared devices after each session. If you suspect unauthorized access or suspicious changes, submit a Security Incident Report from Profile or Settings.',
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

class _PolicyCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;

  const _PolicyCard({
    required this.icon,
    required this.title,
    required this.body,
  });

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
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppTheme.softSurface(context),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.primaryPurple, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary(context),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.5,
              color: AppTheme.textBody(context),
            ),
          ),
        ],
      ),
    );
  }
}
