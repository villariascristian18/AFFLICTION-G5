import 'package:flutter/material.dart';
import '../../models/lexicon_entry.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import 'phrasebook_screen.dart';

class LearnScreen extends StatefulWidget {
  final AppState appState;
  final VoidCallback? onBack;

  const LearnScreen({super.key, required this.appState, this.onBack});

  @override
  State<LearnScreen> createState() => _LearnScreenState();
}

class _LearnScreenState extends State<LearnScreen> {
  String _learningMode = 'flashcards'; // 'flashcards' or 'quiz'
  String _selectedTopic = 'Daily Mix';
  int _currentIndex = 0;
  bool _isFlipped = false;
  int _knownCount = 0;

  static const List<String> _topics = [
    'Daily Mix',
    'Nouns',
    'Verbs',
    'Adjectives',
    'Saved Words',
    'Community',
  ];

  // Quiz state
  int _quizScore = 0;
  int? _selectedAnswerIndex;
  bool _hasAnsweredCurrentQuiz = false;

  List<LexiconEntry> get _deck =>
      widget.appState.getStudyDeck(_selectedTopic, limit: 10);

  void _goBack() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      widget.onBack?.call();
    }
  }

  void _flipCard() {
    setState(() {
      _isFlipped = !_isFlipped;
    });
  }

  void _nextCard(bool knewIt) {
    if (knewIt) {
      widget.appState.recordStudyProgress();
    }
    setState(() {
      if (knewIt) _knownCount++;
      _currentIndex++;
      _isFlipped = false;
    });
  }

  void _restart() {
    setState(() {
      _currentIndex = 0;
      _isFlipped = false;
      _knownCount = 0;
      _quizScore = 0;
      _selectedAnswerIndex = null;
      _hasAnsweredCurrentQuiz = false;
    });
  }

  void _onAnswerSelected(int index, int correctIndex) {
    if (_hasAnsweredCurrentQuiz) return;
    setState(() {
      _selectedAnswerIndex = index;
      _hasAnsweredCurrentQuiz = true;
      if (index == correctIndex) {
        _quizScore++;
        widget.appState.recordStudyProgress();
        widget.appState.showToast('Gompia! Correct answer! (+1)');
      } else {
        widget.appState.showToast('Not quite. Review this word!');
      }
    });
  }

  void _nextQuizQuestion() {
    setState(() {
      _currentIndex++;
      _selectedAnswerIndex = null;
      _hasAnsweredCurrentQuiz = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final total = _deck.length;
    final isDone = _currentIndex >= total;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              color: AppColors.darkForest,
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: _goBack,
                  ),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Text(
                      'Learn words',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),

                  // Mode Toggle
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F4D3A),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    padding: const EdgeInsets.all(3),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildModeButton(
                          title: 'Cards',
                          mode: 'flashcards',
                          icon: Icons.style_outlined,
                        ),
                        _buildModeButton(
                          title: 'Quiz',
                          mode: 'quiz',
                          icon: Icons.quiz_outlined,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // Topic Deck Selector
            SizedBox(
              height: 46,
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
                scrollDirection: Axis.horizontal,
                itemCount: _topics.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, idx) {
                  final topic = _topics[idx];
                  final selected = topic == _selectedTopic;
                  return InkWell(
                    onTap: () {
                      setState(() {
                        _selectedTopic = topic;
                        _restart();
                      });
                    },
                    borderRadius: BorderRadius.circular(999),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.primaryPurple : Colors.white,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: selected ? AppColors.primaryPurple : AppColors.borderLight,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        topic,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: selected ? Colors.white : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // Deck / Quiz Content
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: total == 0
                    ? Center(
                        child: Text(
                          _selectedTopic == 'Saved Words'
                              ? 'No saved words yet. Bookmark words from the Dictionary first!'
                              : 'Loading $_selectedTopic study deck...',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.textMuted,
                          ),
                        ),
                      )
                    : isDone
                        ? _buildCompletionView(total)
                        : (_learningMode == 'flashcards'
                            ? _buildFlashcardView(total)
                            : _buildQuizView(total)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeButton({
    required String title,
    required String mode,
    required IconData icon,
  }) {
    final isSelected = _learningMode == mode;
    return InkWell(
      onTap: () {
        setState(() {
          _learningMode = mode;
          _restart();
        });
      },
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.goldenAmber : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? AppColors.textPrimary : Colors.white70,
            ),
            const SizedBox(width: 4),
            Text(
              title,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: isSelected ? AppColors.textPrimary : Colors.white70,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFlashcardView(int total) {
    final entry = _deck[_currentIndex];
    final progressFactor = (_currentIndex / total).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Progress Labels
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'CARD ${_currentIndex + 1} OF $total',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: AppColors.textMuted,
              ),
            ),
            Text(
              '$_knownCount KNOWN',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: AppColors.verifiedGreen,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Progress Bar
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 6,
            color: AppColors.borderLight,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: progressFactor,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.terracotta,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Interactive Flippable Flashcard
        Expanded(
          child: GestureDetector(
            onTap: _flipCard,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.borderLight, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (!_isFlipped) ...[
                        const Text(
                          'SUBANEN',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: AppColors.deepTerracotta,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          entry.subanen,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (entry.phonetic.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            entry.phonetic,
                            style: const TextStyle(
                              fontSize: 16,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                        if (entry.hasAudio) ...[
                          const SizedBox(height: 14),
                          IconButton(
                            icon: const Icon(Icons.volume_up, size: 28, color: AppColors.terracotta),
                            tooltip: 'Listen to pronunciation',
                            onPressed: () {
                              widget.appState.showToast('Playing audio for "${entry.subanen}"');
                            },
                          ),
                        ],
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: const [
                            Icon(Icons.touch_app_outlined,
                                size: 18, color: AppColors.textMuted),
                            SizedBox(width: 6),
                            Text(
                              'Tap the card to reveal the meaning',
                              style: TextStyle(
                                fontSize: 14,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        if (entry.filipino.isNotEmpty) ...[
                          const Text(
                            'FILIPINO',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.6,
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            entry.filipino,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                        const Text(
                          'ENGLISH',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          entry.english,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),

        // Action Buttons
        if (!_isFlipped) ...[
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _flipCard,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
                elevation: 0,
              ),
              child: const Text(
                'Show meaning',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    onPressed: () => _nextCard(false),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(
                        color: AppColors.primaryGreen,
                        width: 1.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    child: const Text(
                      'Still learning',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryGreen,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () => _nextCard(true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryGreen,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      'I know it',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildQuizView(int total) {
    final currentEntry = _deck[_currentIndex];
    final progressFactor = (_currentIndex / total).clamp(0.0, 1.0);

    // Build 4 multiple choice options
    final correctAnswer = currentEntry.filipino.isNotEmpty
        ? currentEntry.filipino
        : currentEntry.english;
    final List<String> options = [correctAnswer];
    for (final e in _deck) {
      final candidate = e.filipino.isNotEmpty ? e.filipino : e.english;
      if (candidate.isNotEmpty &&
          candidate != correctAnswer &&
          !options.contains(candidate) &&
          options.length < 4) {
        options.add(candidate);
      }
      if (options.length >= 4) break;
    }
    // Fixed deterministic shuffle for the current question
    final correctIndex = (_currentIndex % options.length);
    if (correctIndex != 0 && options.length > 1) {
      final temp = options[0];
      options[0] = options[correctIndex];
      options[correctIndex] = temp;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'QUESTION ${_currentIndex + 1} OF $total',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: AppColors.textMuted,
              ),
            ),
            Text(
              'SCORE: $_quizScore',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: AppColors.verifiedGreen,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Progress track
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Container(
            height: 6,
            color: AppColors.borderLight,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: progressFactor,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.goldenAmber,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 20),

        // Question card
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.borderLight, width: 1.5),
          ),
          child: Column(
            children: [
              const Text(
                'WHAT IS THE FILIPINO MEANING OF:',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                currentEntry.subanen,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                currentEntry.phonetic,
                style: const TextStyle(fontSize: 14, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // 4 Options
        Expanded(
          child: ListView.separated(
            itemCount: options.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final optionText = options[index];
              Color btnBg = Colors.white;
              Color borderCol = AppColors.borderMedium;
              Color textCol = AppColors.textPrimary;

              if (_hasAnsweredCurrentQuiz) {
                if (index == correctIndex) {
                  btnBg = AppColors.lightForest;
                  borderCol = AppColors.verifiedGreen;
                  textCol = AppColors.verifiedGreen;
                } else if (_selectedAnswerIndex == index) {
                  btnBg = const Color(0xFFFDE8E8);
                  borderCol = AppColors.alertRed;
                  textCol = AppColors.alertRed;
                }
              }

              return InkWell(
                onTap: () => _onAnswerSelected(index, correctIndex),
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  decoration: BoxDecoration(
                    color: btnBg,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderCol, width: 1.5),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: borderCol.withValues(alpha: 0.15),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          String.fromCharCode(65 + index),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: borderCol,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          optionText,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: textCol,
                          ),
                        ),
                      ),
                      if (_hasAnsweredCurrentQuiz && index == correctIndex)
                        const Icon(Icons.check_circle, color: AppColors.verifiedGreen)
                      else if (_hasAnsweredCurrentQuiz && _selectedAnswerIndex == index)
                        const Icon(Icons.cancel, color: AppColors.alertRed),
                    ],
                  ),
                ),
              );
            },
          ),
        ),

        // Next Question Button
        if (_hasAnsweredCurrentQuiz)
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: _nextQuizQuestion,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: const Text(
                'Next Question →',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCompletionView(int total) {
    final isQuiz = _learningMode == 'quiz';
    final score = isQuiz ? _quizScore : _knownCount;

    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.borderLight, width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.lightForest,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.emoji_events_outlined,
              color: AppColors.verifiedGreen,
              size: 34,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isQuiz ? 'Quiz Finished!' : 'Deck complete',
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            isQuiz
                ? 'Great effort! You scored $score out of $total questions.'
                : 'You knew $score of $total words. Keep practising to build your Subanen vocabulary.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              height: 1.5,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _restart,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
                elevation: 0,
              ),
              child: Text(
                isQuiz ? 'Take quiz again' : 'Practice again',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton(
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => PhrasebookScreen(
                      appState: widget.appState,
                    ),
                  ),
                );
              },
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.primaryGreen, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: const Text(
                'Open phrasebook',
                style: TextStyle(
                  color: AppColors.primaryGreen,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: OutlinedButton(
              onPressed: _goBack,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: AppColors.borderMedium, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              child: const Text(
                'Back to search',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
