import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/lexicon_entry.dart';
import '../../models/subanen_variety.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/ai_api_key_dialog.dart';
import '../../widgets/smooth_transitions.dart';
import '../../widgets/subalingua_logo.dart';
import 'history_screen.dart';
import 'result_ai_screen.dart';
import 'result_verified_screen.dart';

class TranslateScreen extends StatefulWidget {
  final AppState appState;
  final String initialQuery;
  final bool startListening;
  final bool isTab;
  final bool? keyboardIsOpen;
  final bool autoAskAi;

  const TranslateScreen({
    super.key,
    required this.appState,
    this.initialQuery = '',
    this.startListening = false,
    this.isTab = false,
    this.keyboardIsOpen,
    this.autoAskAi = false,
  });

  @override
  State<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends State<TranslateScreen> {
  late final TextEditingController _controller;
  bool _isSubanenToTarget = false;
  bool _targetIsEnglish = true;
  bool _isAiLoading = false;
  LexiconEntry? _matchedEntry;
  String _translatedText = '';
  String _lastTranslatedInput = '';
  bool _isSaved = false;
  double _swapTurns = 0.0;

  @override
  void initState() {
    super.initState();
    final dir = widget.appState.searchDirection;
    _isSubanenToTarget = dir.startsWith('Subanen');
    _targetIsEnglish = !dir.contains('Tagalog') && !dir.contains('Filipino');
    _controller = TextEditingController(text: widget.initialQuery);
    _controller.addListener(_onTextChanged);
    if (widget.initialQuery.isNotEmpty) {
      _runTranslation(widget.initialQuery);
      if (widget.autoAskAi) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_askAi());
        });
      }
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _controller.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final clean = _controller.text.trim();
    if (clean == _lastTranslatedInput) return;
    _runTranslation(_controller.text);
  }

  void _syncDirection() {
    widget.appState.setSearchDirection(
      _isSubanenToTarget
          ? (_targetIsEnglish ? 'Subanen → English' : 'Subanen → Tagalog')
          : (_targetIsEnglish ? 'English → Subanen' : 'Tagalog → Subanen'),
    );
  }

  void _runTranslation(String raw) {
    final clean = raw.trim();
    _lastTranslatedInput = clean;
    if (clean.isEmpty) {
      setState(() {
        _matchedEntry = null;
        _translatedText = '';
        _isSaved = false;
      });
      return;
    }

    final match =
        !_isSubanenToTarget &&
            widget.appState.selectedSubanenVariety != SubanenVariety.central
        ? null
        : widget.appState.findVerifiedEntry(clean);
    String output = '';
    if (match != null) {
      if (_isSubanenToTarget) {
        if (_targetIsEnglish) {
          output = match.english.isNotEmpty ? match.english : match.filipino;
        } else {
          output = match.filipino.isNotEmpty ? match.filipino : match.english;
        }
      } else {
        output = match.subanen;
      }
    } else {
      output =
          !_isSubanenToTarget &&
              widget.appState.selectedSubanenVariety != SubanenVariety.central
          ? 'No verified dictionary match for ${widget.appState.selectedSubanenVariety}. Tap "Ask AI" for a best-effort translation.'
          : 'No exact SIL dictionary match. Tap "Ask AI" to translate.';
    }

    setState(() {
      _matchedEntry = match;
      _translatedText = output;
      _isSaved = match?.isSaved ?? false;
    });
  }

  void _swapLanguages() {
    setState(() {
      _swapTurns += 0.5;
      _isSubanenToTarget = !_isSubanenToTarget;
      _syncDirection();
    });
    _runTranslation(_controller.text);
  }

  void _toggleEnglishTagalog() {
    setState(() {
      _targetIsEnglish = !_targetIsEnglish;
      _syncDirection();
    });
    _runTranslation(_controller.text);
  }

  Future<void> _askAi() async {
    final clean = _controller.text.trim();
    if (clean.isEmpty || _isAiLoading) return;
    if (!await widget.appState.loadAiApiKey()) return;
    if (!mounted) return;
    if (!widget.appState.hasAiApiKey &&
        widget.appState.findVerifiedEntry(clean) == null) {
      final configured = await showAiApiKeyDialog(context, widget.appState);
      if (!mounted || !configured) return;
    }

    setState(() => _isAiLoading = true);
    widget.appState.addRecentSearch(clean);
    final aiEntry = await widget.appState.searchWithAi(clean);
    if (!mounted) return;
    if (aiEntry == null) {
      setState(() => _isAiLoading = false);
      return;
    }

    final output = _isSubanenToTarget
        ? (_targetIsEnglish
              ? (aiEntry.english.isNotEmpty
                    ? aiEntry.english
                    : aiEntry.filipino)
              : (aiEntry.filipino.isNotEmpty
                    ? aiEntry.filipino
                    : aiEntry.english))
        : aiEntry.subanen;

    setState(() {
      _isAiLoading = false;
      _matchedEntry = aiEntry;
      _translatedText = output;
      _isSaved = false;
    });
    widget.appState.addTranslationHistory(
      sourceText: clean,
      translatedText: output,
      direction: widget.appState.searchDirection,
    );
  }

  void _openDetails() {
    final clean = _controller.text.trim();
    if (clean.isEmpty) return;
    widget.appState.addRecentSearch(clean);
    final entry = _matchedEntry;
    if (entry == null) {
      widget.appState.showToast(
        'Ask AI for a translation before opening details.',
      );
      return;
    }
    if (!entry.isAiSuggestion) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ResultVerifiedScreen(entry: entry, appState: widget.appState),
        ),
      );
    } else {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ResultAiScreen(entry: entry, appState: widget.appState),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sourceLabel = _isSubanenToTarget
        ? 'Subanen'
        : (_targetIsEnglish ? 'English' : 'Tagalog');
    final targetLabel = _isSubanenToTarget
        ? (_targetIsEnglish ? 'English' : 'Tagalog')
        : 'Subanen';
    final keyboardIsOpen =
        widget.keyboardIsOpen ?? MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      body: Container(
        decoration: AppTheme.pageBackground(context),
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              // Top Bar on Luminous Blue Gradient (matches Right Screen)
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (!widget.isTab && Navigator.canPop(context))
                      _CircleTopBtn(
                        icon: Icons.arrow_back,
                        onTap: () => Navigator.pop(context),
                      )
                    else
                      _CircleTopBtn(
                        icon: Icons.history_rounded,
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  HistoryScreen(appState: widget.appState),
                            ),
                          );
                        },
                      ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SubaLinguaLogo(size: 28),
                        const SizedBox(width: 8),
                        Text(
                          'Translate',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Top Blue Input Section + Overlapping Swap + Bottom White Output Card
              Expanded(
                child: Stack(
                  children: [
                    Column(
                      children: [
                        // Top Half: Large White Text Directly on Blue Gradient
                        Expanded(
                          flex: 5,
                          child: Padding(
                            padding: EdgeInsets.fromLTRB(
                              22,
                              8,
                              22,
                              keyboardIsOpen ? 12 : 26,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _controller,
                                    maxLines: null,
                                    expands: true,
                                    textInputAction: TextInputAction.search,
                                    onSubmitted: (_) {
                                      final clean = _controller.text.trim();
                                      if (clean.isEmpty) return;
                                      if (_matchedEntry != null) {
                                        widget.appState.addTranslationHistory(
                                          sourceText: clean,
                                          translatedText: _translatedText,
                                          direction:
                                              widget.appState.searchDirection,
                                        );
                                      } else {
                                        _askAi();
                                      }
                                    },
                                    style: TextStyle(
                                      fontSize: 23,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.textPrimary(context),
                                      height: 1.32,
                                    ),
                                    cursorColor: AppColors.primaryPurple,
                                    decoration: InputDecoration(
                                      hintText: 'Write text in $sourceLabel...',
                                      hintStyle: TextStyle(
                                        fontSize: 21,
                                        fontWeight: FontWeight.w500,
                                        color: AppTheme.textMuted(context),
                                      ),
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      contentPadding: EdgeInsets.zero,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                // Source Action Row: Copy, Speaker, Language Dropdown Pill
                                Row(
                                  children: [
                                    _CircleActionIcon(
                                      icon: Icons.copy_outlined,
                                      onTap: () {
                                        if (_controller.text
                                            .trim()
                                            .isNotEmpty) {
                                          Clipboard.setData(
                                            ClipboardData(
                                              text: _controller.text.trim(),
                                            ),
                                          );
                                          widget.appState.showToast(
                                            'Copied text',
                                          );
                                        }
                                      },
                                    ),
                                    const SizedBox(width: 10),
                                    _CircleActionIcon(
                                      icon: Icons.volume_up_outlined,
                                      onTap: () {
                                        if (_controller.text
                                            .trim()
                                            .isNotEmpty) {
                                          widget.appState.showToast(
                                            'Playing audio for "${_controller.text.trim()}"',
                                          );
                                        }
                                      },
                                    ),
                                    if (_controller.text.isNotEmpty) ...[
                                      const SizedBox(width: 10),
                                      _CircleActionIcon(
                                        icon: Icons.close_rounded,
                                        onTap: () {
                                          _controller.clear();
                                          _runTranslation('');
                                        },
                                      ),
                                    ],
                                    const Spacer(),
                                    _LanguageDropdownPill(
                                      label: sourceLabel,
                                      badge: _badgeFor(sourceLabel),
                                      badgeColor: _colorFor(sourceLabel),
                                      onTap: _isSubanenToTarget
                                          ? null
                                          : _toggleEnglishTagalog,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Bottom Half: Crisp White Rounded Card
                        if (!keyboardIsOpen)
                          Expanded(
                            flex: 6,
                            child: FadeSlideIn(
                              duration: const Duration(milliseconds: 340),
                              offsetY: 18,
                              child: Container(
                                margin: EdgeInsets.fromLTRB(
                                  14,
                                  0,
                                  14,
                                  widget.isTab && !keyboardIsOpen ? 96 : 16,
                                ),
                                padding: EdgeInsets.fromLTRB(
                                  20,
                                  keyboardIsOpen ? 12 : 22,
                                  20,
                                  keyboardIsOpen ? 8 : 16,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.glassFill(
                                    context,
                                    opacity: 0.85,
                                  ),
                                  borderRadius: BorderRadius.circular(28),
                                  border: Border.all(
                                    color: AppTheme.glassBorder(context),
                                    width: 1.2,
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    // Target Action Row: Mic (Coming Soon), Speaker, Language Dropdown Pill
                                    Row(
                                      children: [
                                        _CircleActionIcon(
                                          icon: Icons.mic_none_rounded,
                                          bgColor:
                                              AppColors.softLavenderSurface,
                                          iconColor: AppColors.primaryPurple,
                                          onTap: () => widget.appState.showToast(
                                            'Voice Translator is coming soon!',
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        _CircleActionIcon(
                                          icon: Icons.volume_up_outlined,
                                          bgColor:
                                              AppColors.softLavenderSurface,
                                          iconColor: AppColors.textPrimary,
                                          onTap: () {
                                            if (_translatedText.isNotEmpty) {
                                              widget.appState.showToast(
                                                'Playing translated audio',
                                              );
                                            }
                                          },
                                        ),
                                        const Spacer(),
                                        _LanguageDropdownPill(
                                          label: targetLabel,
                                          badge: _badgeFor(targetLabel),
                                          badgeColor: _colorFor(targetLabel),
                                          bgColor:
                                              AppColors.softLavenderSurface,
                                          onTap: _isSubanenToTarget
                                              ? _toggleEnglishTagalog
                                              : null,
                                        ),
                                      ],
                                    ),
                                    if (!_isSubanenToTarget) ...[
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.language_rounded,
                                            size: 17,
                                            color: AppTheme.textMuted(context),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Subanen variety',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: AppTheme.textBody(context),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Align(
                                              alignment: Alignment.centerRight,
                                              child: DropdownButtonHideUnderline(
                                                child: DropdownButton<String>(
                                                  value: widget
                                                      .appState
                                                      .selectedSubanenVariety,
                                                  isDense: true,
                                                  isExpanded: true,
                                                  items: SubanenVariety.options
                                                      .map(
                                                        (
                                                          variety,
                                                        ) => DropdownMenuItem(
                                                          value: variety,
                                                          child: Text(
                                                            variety,
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style:
                                                                const TextStyle(
                                                                  fontSize: 12,
                                                                ),
                                                          ),
                                                        ),
                                                      )
                                                      .toList(),
                                                  onChanged: (variety) {
                                                    if (variety == null) {
                                                      return;
                                                    }
                                                    widget.appState
                                                        .setSelectedSubanenVariety(
                                                          variety,
                                                        );
                                                    _runTranslation(
                                                      _controller.text,
                                                    );
                                                  },
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (widget
                                              .appState
                                              .selectedSubanenVariety !=
                                          SubanenVariety.central)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            left: 23,
                                            top: 2,
                                          ),
                                          child: Text(
                                            'No verified references for this variety; ask a fluent speaker to review AI output.',
                                            style: TextStyle(
                                              fontSize: 10,
                                              color: AppTheme.textMuted(
                                                context,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                    const SizedBox(height: 16),

                                    // Translated Output Text
                                    Expanded(
                                      child: SingleChildScrollView(
                                        child: AnimatedSwitcher(
                                          duration: const Duration(
                                            milliseconds: 300,
                                          ),
                                          switchInCurve: Curves.easeOutBack,
                                          transitionBuilder:
                                              (child, animation) {
                                                return FadeTransition(
                                                  opacity: animation,
                                                  child: SlideTransition(
                                                    position: Tween<Offset>(
                                                      begin: const Offset(
                                                        0,
                                                        0.12,
                                                      ),
                                                      end: Offset.zero,
                                                    ).animate(animation),
                                                    child: child,
                                                  ),
                                                );
                                              },
                                          child: Align(
                                            key: ValueKey<String>(
                                              _translatedText,
                                            ),
                                            alignment: Alignment.topLeft,
                                            child: Text(
                                              _translatedText.isEmpty
                                                  ? 'Translation appears here...'
                                                  : _translatedText,
                                              style: TextStyle(
                                                fontSize: 18,
                                                fontWeight:
                                                    _translatedText.isEmpty
                                                    ? FontWeight.w400
                                                    : FontWeight.w600,
                                                color: _translatedText.isEmpty
                                                    ? AppTheme.textMuted(
                                                        context,
                                                      )
                                                    : AppTheme.textPrimary(
                                                        context,
                                                      ),
                                                height: 1.45,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),

                                    const SizedBox(height: 10),
                                    // Footer row: Ask AI, Copy, Details, Bookmark, Voice Coming Soon label
                                    Row(
                                      children: [
                                        InkWell(
                                          onTap: _askAi,
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 7,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppColors.primaryPurple,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                if (_isAiLoading)
                                                  const SizedBox(
                                                    width: 12,
                                                    height: 12,
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                          color: Colors.white,
                                                        ),
                                                  )
                                                else
                                                  const Icon(
                                                    Icons.auto_awesome,
                                                    size: 14,
                                                    color: Colors.white,
                                                  ),
                                                const SizedBox(width: 5),
                                                const Text(
                                                  'Ask AI',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    color: Colors.white,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Expanded(
                                          child: Text(
                                            'Voice Translator • Coming Soon',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(
                                            minWidth: 34,
                                            minHeight: 34,
                                          ),
                                          icon: const Icon(
                                            Icons.open_in_new_rounded,
                                            size: 19,
                                            color: AppColors.textBody,
                                          ),
                                          onPressed: _openDetails,
                                        ),
                                        IconButton(
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(
                                            minWidth: 34,
                                            minHeight: 34,
                                          ),
                                          icon: Icon(
                                            _isSaved
                                                ? Icons.favorite
                                                : Icons.favorite_border,
                                            size: 20,
                                            color: _isSaved
                                                ? const Color(0xFFE04F70)
                                                : AppColors.textBody,
                                          ),
                                          onPressed: () {
                                            if (_matchedEntry != null) {
                                              widget.appState.toggleSaveWord(
                                                _matchedEntry!.id,
                                              );
                                              setState(
                                                () => _isSaved = !_isSaved,
                                              );
                                            }
                                          },
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),

                    // Overlapping Center Swap Button on the Blue/White Seam
                    if (!keyboardIsOpen)
                      Positioned.fill(
                        child: Align(
                          alignment: const Alignment(0, -0.09),
                          child: InkWell(
                            onTap: _swapLanguages,
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: AppColors.cardWhite.withValues(
                                  alpha: 0.94,
                                ),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppColors.neonCyan.withValues(
                                    alpha: 0.5,
                                  ),
                                  width: 1.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.35),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: AnimatedRotation(
                                turns: _swapTurns,
                                duration: const Duration(milliseconds: 420),
                                curve: Curves.easeOutBack,
                                child: const Icon(
                                  Icons.swap_vert_rounded,
                                  color: AppColors.primaryPurple,
                                  size: 22,
                                ),
                              ),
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

class _CircleTopBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleTopBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.cardWhite.withValues(alpha: 0.80),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
        ),
        child: Icon(icon, color: AppColors.textPrimary, size: 20),
      ),
    );
  }
}

class _CircleActionIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color bgColor;
  final Color iconColor;

  const _CircleActionIcon({
    required this.icon,
    required this.onTap,
    this.bgColor = AppColors.softLavenderSurface,
    this.iconColor = AppColors.textPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
        child: Icon(icon, color: iconColor, size: 18),
      ),
    );
  }
}

class _LanguageDropdownPill extends StatelessWidget {
  final String label;
  final String badge;
  final Color badgeColor;
  final Color bgColor;
  final VoidCallback? onTap;

  const _LanguageDropdownPill({
    required this.label,
    required this.badge,
    required this.badgeColor,
    this.bgColor = AppColors.softLavenderSurface,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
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
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16,
                color: AppColors.textMuted,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
