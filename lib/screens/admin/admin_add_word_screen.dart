import 'package:flutter/material.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/smooth_transitions.dart';

class AdminAddWordScreen extends StatefulWidget {
  final AppState appState;

  const AdminAddWordScreen({super.key, required this.appState});

  @override
  State<AdminAddWordScreen> createState() => _AdminAddWordScreenState();
}

class _AdminAddWordScreenState extends State<AdminAddWordScreen> {
  final _subanenController = TextEditingController();
  final _englishController = TextEditingController();
  final _filipinoController = TextEditingController();
  final _phoneticController = TextEditingController();
  final _exampleController = TextEditingController();
  final _noteController = TextEditingController();

  String _partOfSpeech = 'Word';
  bool _isAiLoading = false;

  static const List<String> _posOptions = [
    'Word',
    'Noun',
    'Verb',
    'Adjective',
    'Adverb',
    'Pronoun',
    'Particle',
    'Phrase',
  ];

  @override
  void dispose() {
    _subanenController.dispose();
    _englishController.dispose();
    _filipinoController.dispose();
    _phoneticController.dispose();
    _exampleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  bool get _isReady =>
      _subanenController.text.trim().isNotEmpty &&
      _englishController.text.trim().isNotEmpty &&
      _filipinoController.text.trim().isNotEmpty;

  Future<void> _autoFillWithAi() async {
    final word = _subanenController.text.trim();
    if (word.isEmpty || _isAiLoading) return;
    setState(() => _isAiLoading = true);
    final ai = await widget.appState.searchWithAi(word);
    if (!mounted) return;
    if (ai == null) {
      setState(() => _isAiLoading = false);
      return;
    }
    setState(() {
      _isAiLoading = false;
      if (_englishController.text.trim().isEmpty) {
        _englishController.text = ai.english;
      }
      if (_filipinoController.text.trim().isEmpty) {
        _filipinoController.text = ai.filipino;
      }
      if (_phoneticController.text.trim().isEmpty && ai.phonetic.isNotEmpty) {
        _phoneticController.text = ai.phonetic;
      }
      if (_exampleController.text.trim().isEmpty &&
          ai.exampleSubanen.isNotEmpty) {
        _exampleController.text = ai.exampleSubanen;
      }
      if (_noteController.text.trim().isEmpty && ai.culturalNote.isNotEmpty) {
        _noteController.text = ai.culturalNote;
      }
    });
    widget.appState.showToast('Gemini AI pre-filled word details.');
  }

  Future<void> _publishWord() async {
    if (!_isReady) return;
    final published = await widget.appState.adminAddVerifiedWord(
      subanen: _subanenController.text,
      english: _englishController.text,
      filipino: _filipinoController.text,
      phonetic: _phoneticController.text,
      partOfSpeech: _partOfSpeech,
      exampleSubanen: _exampleController.text,
      culturalNote: _noteController.text,
    );
    if (mounted && published) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: AppTheme.pastelPageBackground,
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.arrow_back,
                          color: AppColors.textPrimary,
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Admin: Add Verified Word',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                  child: FadeSlideIn(
                    duration: const Duration(milliseconds: 380),
                    offsetY: 22,
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.cardWhite.withValues(alpha: 0.80),
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.35),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Subanen Word *',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _isAiLoading
                                    ? null
                                    : _autoFillWithAi,
                                icon: _isAiLoading
                                    ? const SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.auto_awesome, size: 15),
                                label: const Text('AI Fill'),
                              ),
                            ],
                          ),
                          TextField(
                            controller: _subanenController,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText: 'e.g., Gompia',
                            ),
                          ),
                          const SizedBox(height: 14),

                          const Text(
                            'Part of Speech',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: _posOptions.map((pos) {
                              final selected = _partOfSpeech == pos;
                              return ChoiceChip(
                                label: Text(pos),
                                selected: selected,
                                onSelected: (_) =>
                                    setState(() => _partOfSpeech = pos),
                                selectedColor: AppColors.primaryPurple,
                                backgroundColor: AppColors.softLavenderSurface,
                                labelStyle: TextStyle(
                                  color: selected
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                showCheckmark: false,
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 14),

                          const Text(
                            'English Definition *',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _englishController,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText: 'e.g., Good, well, fine',
                            ),
                          ),
                          const SizedBox(height: 14),

                          const Text(
                            'Tagalog / Filipino Translation *',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _filipinoController,
                            onChanged: (_) => setState(() {}),
                            decoration: const InputDecoration(
                              hintText: 'e.g., Mabuti, maganda',
                            ),
                          ),
                          const SizedBox(height: 14),

                          const Text(
                            'Phonetic Pronunciation',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _phoneticController,
                            decoration: const InputDecoration(
                              hintText: 'e.g., /gom·pi·a/',
                            ),
                          ),
                          const SizedBox(height: 14),

                          const Text(
                            'Example Sentence (Subanen)',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _exampleController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              hintText: 'e.g., Gompia gendaw kanitu.',
                            ),
                          ),
                          const SizedBox(height: 14),

                          const Text(
                            'Cultural / Dialect Note',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _noteController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              hintText: 'e.g., Central Subanen greeting root.',
                            ),
                          ),
                          const SizedBox(height: 22),

                          SizedBox(
                            height: 52,
                            child: ElevatedButton.icon(
                              onPressed: _isReady ? _publishWord : null,
                              icon: const Icon(
                                Icons.verified_rounded,
                                size: 19,
                              ),
                              label: const Text(
                                'Publish Verified Word',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryPurple,
                                disabledBackgroundColor: AppColors.borderLight,
                                foregroundColor: Colors.white,
                                disabledForegroundColor: AppColors.textMuted,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                elevation: 0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
