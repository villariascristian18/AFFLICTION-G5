import 'package:flutter/material.dart';

import '../../models/lexicon_entry.dart';
import '../../models/user_profile.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/status_pill.dart';
import '../../widgets/subalingua_logo.dart';
import '../contribute/contribute_screen.dart';
import '../reviewer/reviewer_screen.dart';
import 'result_verified_screen.dart';

class CommunityHubScreen extends StatefulWidget {
  final AppState appState;
  final bool isTab;

  const CommunityHubScreen({
    super.key,
    required this.appState,
    this.isTab = false,
  });

  @override
  State<CommunityHubScreen> createState() => _CommunityHubScreenState();
}

class _CommunityHubScreenState extends State<CommunityHubScreen> {
  Future<void> _confirmDelete(LexiconEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete community post?'),
        content: Text(
          'Delete “${entry.subanen}” and its recorded audio from Firebase? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final deleted = await widget.appState.deleteCommunityPost(entry.id);
    if (mounted && deleted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final posts = state.communityPosts;
    final pendingCount = state.pendingCount;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Container(
        decoration: AppTheme.pageBackground(context),
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
                child: Row(
                  children: [
                    if (!widget.isTab && Navigator.canPop(context)) ...[
                      InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.arrow_back,
                            color: AppColors.textPrimary,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    const SubaLinguaLogo(size: 32),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Community Hub',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                    ),
                    if (state.currentUser.role == UserRole.admin)
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.cardWhite.withValues(alpha: 0.82),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.16),
                          ),
                        ),
                        child: TextButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ReviewerScreen(appState: state),
                              ),
                            ).then((_) => setState(() {}));
                          },
                          icon: const Icon(
                            Icons.verified_user_outlined,
                            size: 16,
                          ),
                          label: Text('Admin ($pendingCount)'),
                        ),
                      ),
                  ],
                ),
              ),

              // Post a Word Banner
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.softLavenderSurface,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'Share a Subanen word',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Add definition, Tagalog, and English. Admin verifies before posting.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textBody,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ContributeScreen(appState: state),
                            ),
                          ).then((_) => setState(() {}));
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primaryPurple,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                          elevation: 0,
                        ),
                        child: const Text('Post'),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Verified Community Posts List
              Expanded(
                child: posts.isEmpty
                    ? const Center(
                        child: Text(
                          'No verified community posts yet.\nBe the first to submit a word for admin verification!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            color: AppColors.textMuted,
                            height: 1.5,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                        itemCount: posts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final entry = posts[index];
                          return InkWell(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ResultVerifiedScreen(
                                    entry: entry,
                                    appState: state,
                                  ),
                                ),
                              );
                            },
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppTheme.glassFill(
                                  context,
                                  opacity: 0.84,
                                ),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: AppTheme.glassBorder(context),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          entry.subanen,
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      const VerifiedPill(compact: true),
                                      if (state.currentUser.role ==
                                          UserRole.admin)
                                        IconButton(
                                          tooltip: 'Delete community post',
                                          onPressed: () =>
                                              _confirmDelete(entry),
                                          icon: const Icon(
                                            Icons.delete_outline,
                                            color: AppColors.alertRed,
                                          ),
                                        ),
                                    ],
                                  ),
                                  if (entry.meaning.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      entry.meaning,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textBody,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      if (entry.filipino.isNotEmpty)
                                        _TagChip(
                                          label: 'Tagalog: ${entry.filipino}',
                                          bg: AppColors.softMintSurface,
                                          fg: AppColors.verifiedGreen,
                                        ),
                                      if (entry.english.isNotEmpty)
                                        _TagChip(
                                          label: 'English: ${entry.english}',
                                          bg: AppColors.softLavenderSurface,
                                          fg: AppColors.primaryPurple,
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Posted by ${entry.submittedBy} • Verified by Admin',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  final String label;
  final Color bg;
  final Color fg;

  const _TagChip({required this.label, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}
