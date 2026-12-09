import 'package:flutter/material.dart';

import '../../models/lexicon_entry.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/glass_card.dart';
import '../../widgets/smooth_transitions.dart';
import '../../widgets/status_pill.dart';
import '../../widgets/subalingua_logo.dart';
import '../auth/onboarding_screen.dart';
import 'history_screen.dart';
import 'language_guide_screen.dart';
import 'learn_screen.dart';
import 'notifications_screen.dart';
import 'phrasebook_screen.dart';
import 'reports_screen.dart';
import 'result_verified_screen.dart';
import 'settings_screen.dart';
import 'translate_screen.dart';

class HomeScreen extends StatefulWidget {
  final AppState appState;
  final Function(int) onNavigateTab;

  const HomeScreen({
    super.key,
    required this.appState,
    required this.onNavigateTab,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchController = TextEditingController();
  List<LexiconEntry> _liveMatches = [];
  String _lastSearchQuery = '';
  bool _isAiLoading = false;
  String _sourceLang = 'English';
  String _targetLang = 'Subanen';
  double _swapTurns = 0.0;

  static const List<String> _langs = ['English', 'Tagalog', 'Subanen'];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim();
    if (query == _lastSearchQuery) return;
    _lastSearchQuery = query;
    if (query.isEmpty) {
      setState(() => _liveMatches = const []);
    } else {
      setState(() {
        _liveMatches = widget.appState.searchMatches(query, limit: 15);
      });
    }
  }

  void _syncHomeDirection() {
    widget.appState.setSearchDirection('$_sourceLang → $_targetLang');
  }

  void _swapCardLanguages() {
    setState(() {
      _swapTurns += 0.5;
      final tmp = _sourceLang;
      _sourceLang = _targetLang;
      _targetLang = tmp;
    });
    _syncHomeDirection();
  }

  void _cycleSourceLang() {
    setState(() {
      final nextIdx = (_langs.indexOf(_sourceLang) + 1) % _langs.length;
      _sourceLang = _langs[nextIdx];
      if (_sourceLang == _targetLang) {
        _targetLang = _sourceLang == 'Subanen' ? 'English' : 'Subanen';
      }
    });
    _syncHomeDirection();
  }

  void _cycleTargetLang() {
    setState(() {
      final nextIdx = (_langs.indexOf(_targetLang) + 1) % _langs.length;
      _targetLang = _langs[nextIdx];
      if (_targetLang == _sourceLang) {
        _sourceLang = _targetLang == 'Subanen' ? 'English' : 'Subanen';
      }
    });
    _syncHomeDirection();
  }

  Future<void> _executeSearch(String query) async {
    final clean = query.trim();
    if (clean.isEmpty || _isAiLoading) return;

    widget.appState.addRecentSearch(clean);
    final verifiedMatch = widget.appState.findVerifiedEntry(clean);
    if (verifiedMatch != null &&
        (clean.toLowerCase() == verifiedMatch.subanen.toLowerCase() ||
            clean.toLowerCase() == verifiedMatch.filipino.toLowerCase() ||
            clean.toLowerCase() == verifiedMatch.english.toLowerCase())) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ResultVerifiedScreen(
            entry: verifiedMatch,
            appState: widget.appState,
          ),
        ),
      );
    } else {
      _openTranslator(initialQuery: clean);
    }
  }

  void _openTranslator({String initialQuery = '', bool autoAskAi = false}) {
    _syncHomeDirection();
    final route = Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => TranslateScreen(
          appState: widget.appState,
          initialQuery: initialQuery,
          autoAskAi: autoAskAi,
        ),
      ),
    );
    if (autoAskAi) {
      route.whenComplete(() {
        if (mounted) setState(() => _isAiLoading = false);
      });
    }
  }

  void _showQuickMenu() {
    final state = widget.appState;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardWhite,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.borderMedium,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                  leading: const Icon(
                    Icons.auto_awesome,
                    color: AppColors.primaryPurple,
                  ),
                  title: const Text('Welcome Tour'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const OnboardingScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.school_rounded,
                    color: AppColors.primaryPurple,
                  ),
                  title: const Text('Flashcards & Quiz'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => LearnScreen(appState: state),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: AppColors.primaryPurple,
                  ),
                  title: const Text('Everyday Phrasebook'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PhrasebookScreen(appState: state),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.public_rounded,
                    color: AppColors.primaryPurple,
                  ),
                  title: const Text('Subanen Language Guide'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const LanguageGuideScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.assessment_outlined,
                    color: AppColors.primaryPurple,
                  ),
                  title: const Text('Summary Reports'),
                  onTap: () {
                    Navigator.pop(ctx);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ReportsScreen(appState: state),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.settings_outlined,
                    color: AppColors.primaryPurple,
                  ),
                  title: const Text('Settings'),
                  onTap: () {
                    Navigator.pop(ctx);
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
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;

    return Container(
      decoration: AppTheme.pageBackground(context),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Bar matching Middle Screen: Menu, Search, Bell, History Pill
            Row(
              children: [
                _TopCircleButton(
                  icon: Icons.menu_rounded,
                  onTap: _showQuickMenu,
                ),
                const SizedBox(width: 10),
                _TopCircleButton(
                  icon: Icons.search_rounded,
                  onTap: () => widget.onNavigateTab(1),
                ),
                const SizedBox(width: 10),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _TopCircleButton(
                      icon: Icons.notifications_none_rounded,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                NotificationsScreen(appState: state),
                          ),
                        );
                      },
                    ),
                    if (state.unreadNotificationCount > 0)
                      Positioned(
                        top: -2,
                        right: -2,
                        child: Container(
                          width: 16,
                          height: 16,
                          decoration: const BoxDecoration(
                            color: AppColors.darkInk,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${state.unreadNotificationCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const Spacer(),
                InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => HistoryScreen(appState: state),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.glassFill(context, opacity: 0.85),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: AppTheme.glassBorder(context)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.history_rounded,
                          size: 16,
                          color: AppTheme.textPrimary(context),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'History',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),

            // 3D Glowing Frosted Logo Centerpiece
            FadeSlideIn(
              duration: const Duration(milliseconds: 520),
              offsetY: 26,
              child: FloatingPulse(
                floatDistance: 8,
                scaleAmount: 0.045,
                child: Center(
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.white.withValues(alpha: 0.45),
                          blurRadius: 28,
                          spreadRadius: 4,
                        ),
                        BoxShadow(
                          color: const Color(0xFF475CE0)
                              .withValues(alpha: 0.28),
                          blurRadius: 24,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: const SubaLinguaLogo(size: 112),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 18),

            // Centered Hero Title
            Text(
              'SubaLingua',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary(context),
                height: 1.15,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'English, Tagalog & Subanen • SIL Dictionary',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppTheme.textMuted(context),
              ),
            ),

            const SizedBox(height: 20),

            // Glassmorphic Translation Card
            FadeSlideIn(
              duration: const Duration(milliseconds: 520),
              delay: const Duration(milliseconds: 110),
              offsetY: 32,
              child: GlassCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                borderRadius: 24,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Source <-> Target Language Selector Row
                    Row(
                      children: [
                        Expanded(
                          child: _LanguageChipSelector(
                            label: _sourceLang,
                            badge: _badgeFor(_sourceLang),
                            badgeColor: _colorFor(_sourceLang),
                            onTap: _cycleSourceLang,
                          ),
                        ),
                        IconButton(
                          onPressed: _swapCardLanguages,
                          icon: AnimatedRotation(
                            turns: _swapTurns,
                            duration: const Duration(milliseconds: 400),
                            curve: Curves.easeOutBack,
                            child: const Icon(
                              Icons.swap_horiz_rounded,
                              color: AppColors.primaryPurple,
                              size: 22,
                            ),
                          ),
                        ),
                        Expanded(
                          child: _LanguageChipSelector(
                            label: _targetLang,
                            badge: _badgeFor(_targetLang),
                            badgeColor: _colorFor(_targetLang),
                            onTap: _cycleTargetLang,
                          ),
                        ),
                      ],
                    ),
                    const Divider(color: AppColors.borderSubtle, height: 18),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchController,
                            maxLines: 3,
                            minLines: 2,
                            textInputAction: TextInputAction.search,
                            onSubmitted: _executeSearch,
                            style: const TextStyle(
                              fontSize: 15,
                              color: AppColors.textPrimary,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Write your translate here...',
                              hintStyle: TextStyle(
                                fontSize: 14,
                                color: AppColors.textMuted,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: () {
                            final q = _searchController.text.trim();
                            if (q.isEmpty) {
                              state.showToast(
                                'Voice Translator is coming soon!',
                              );
                            } else {
                              _openTranslator(initialQuery: q);
                            }
                          },
                          borderRadius: BorderRadius.circular(999),
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryPurple,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _searchController.text.trim().isEmpty
                                  ? Icons.mic_none_rounded
                                  : Icons.arrow_forward_rounded,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Live Dictionary Matches while typing
            if (_liveMatches.isNotEmpty)
              GlassCard(
                margin: const EdgeInsets.only(top: 12),
                padding: EdgeInsets.zero,
                borderRadius: 20,
                child: Column(
                  children: _liveMatches.take(6).map((entry) {
                    return Material(
                      color: Colors.transparent,
                      child: ListTile(
                        dense: true,
                        title: Text(
                          entry.subanen,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          entry.english,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: const VerifiedPill(compact: true),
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
                      ),
                    );
                  }).toList(),
                ),
              ),

            if (_searchController.text.trim().isNotEmpty)
              GlassCard(
                margin: const EdgeInsets.only(top: 10),
                padding: EdgeInsets.zero,
                borderRadius: 18,
                child: Material(
                  color: Colors.transparent,
                  child: ListTile(
                    leading: const Icon(
                      Icons.auto_awesome,
                      color: AppColors.primaryPurple,
                    ),
                    title: Text(
                      'Ask Gemini AI about "${_searchController.text.trim()}"',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    trailing: _isAiLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.arrow_forward_rounded),
                    onTap: () {
                      final clean = _searchController.text.trim();
                      if (clean.isEmpty || _isAiLoading) return;
                      _syncHomeDirection();
                      setState(() => _isAiLoading = true);
                      _openTranslator(initialQuery: clean, autoAskAi: true);
                    },
                  ),
                ),
              ),

            const SizedBox(height: 18),

            // Quick Feature Tiles (Dictionary, Community Hub, Voice Coming Soon, Study)
            FadeSlideIn(
              duration: const Duration(milliseconds: 520),
              delay: const Duration(milliseconds: 200),
              offsetY: 30,
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _GlassActionTile(
                          icon: Icons.menu_book_rounded,
                          title: 'Dictionary',
                          subtitle: '${state.lexicon.length} words',
                          onTap: () => widget.onNavigateTab(1),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _GlassActionTile(
                          icon: Icons.forum_rounded,
                          title: 'Community Hub',
                          subtitle: '${state.communityPosts.length} verified',
                          onTap: () => widget.onNavigateTab(3),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _GlassActionTile(
                          icon: Icons.school_rounded,
                          title: 'Study & Practice',
                          subtitle: '${state.studyStreak}d streak • Flashcards',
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
                      const SizedBox(width: 12),
                      Expanded(
                        child: _GlassActionTile(
                          icon: Icons.assessment_rounded,
                          title: 'Summary Reports',
                          subtitle: 'Progress & metrics',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ReportsScreen(appState: state),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            if (state.wordOfTheDay != null) ...[
              const SizedBox(height: 16),
              InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ResultVerifiedScreen(
                        entry: state.wordOfTheDay!,
                        appState: state,
                      ),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: AppTheme.frostedCardDecoration,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'WORD OF THE DAY',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.7,
                                color: AppColors.primaryPurple,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              state.wordOfTheDay!.subanen,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              state.wordOfTheDay!.english,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textBody,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                        color: AppColors.primaryPurple,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _badgeFor(String lang) {
    switch (lang) {
      case 'English':
        return 'EN';
      case 'Tagalog':
        return 'TL';
      default:
        return 'SB';
    }
  }

  Color _colorFor(String lang) {
    switch (lang) {
      case 'English':
        return const Color(0xFF22A06B);
      case 'Tagalog':
        return const Color(0xFFE04F70);
      default:
        return AppColors.primaryPurple;
    }
  }
}

class _TopCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _TopCircleButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppTheme.glassFill(context, opacity: 0.85),
          shape: BoxShape.circle,
          border: Border.all(color: AppTheme.glassBorder(context)),
        ),
        child: Icon(icon, color: AppTheme.textPrimary(context), size: 20),
      ),
    );
  }
}

class _LanguageChipSelector extends StatelessWidget {
  final String label;
  final String badge;
  final Color badgeColor;
  final VoidCallback onTap;

  const _LanguageChipSelector({
    required this.label,
    required this.badge,
    required this.badgeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: AppTheme.softSurface(context),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: badgeColor,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                badge,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _GlassActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        borderRadius: 20,
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppTheme.softSurface(context),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: AppColors.primaryPurple, size: 19),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary(context),
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textMuted(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
