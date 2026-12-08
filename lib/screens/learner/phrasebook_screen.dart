import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/lexicon_entry.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import 'result_verified_screen.dart';

class PhrasebookScreen extends StatefulWidget {
  final AppState appState;

  const PhrasebookScreen({super.key, required this.appState});

  @override
  State<PhrasebookScreen> createState() => _PhrasebookScreenState();
}

class _PhrasebookScreenState extends State<PhrasebookScreen> {
  String _selectedCategory = 'All';
  String _filterQuery = '';
  int? _expandedPhraseId;
  int? _playingPhraseId;

  final List<String> _categories = ['All', 'Greetings', 'Market', 'Family', 'Travel'];

  void _togglePlay(int id) {
    setState(() {
      if (_playingPhraseId == id) {
        _playingPhraseId = null;
      } else {
        _playingPhraseId = id;
      }
    });

    if (_playingPhraseId != null) {
      // Auto reset playing after 2 seconds
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted && _playingPhraseId == id) {
          setState(() {
            _playingPhraseId = null;
          });
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final phrases = widget.appState.phrasebook.where((p) {
      final matchesCategory = _selectedCategory == 'All' || p.category == _selectedCategory;
      final q = _filterQuery.trim().toLowerCase();
      final matchesQuery = q.isEmpty ||
          p.subanen.toLowerCase().contains(q) ||
          p.filipino.toLowerCase().contains(q) ||
          p.english.toLowerCase().contains(q);
      return matchesCategory && matchesQuery;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Top Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
              color: AppColors.darkForest,
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 4),
                  const Expanded(
                    child: Text(
                      'Phrasebook',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // In-Screen Search Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Container(
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.borderMedium),
                ),
                child: TextField(
                  onChanged: (v) => setState(() => _filterQuery = v),
                  decoration: const InputDecoration(
                    hintText: 'Filter everyday phrases...',
                    prefixIcon: Icon(Icons.search, size: 20),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),

            // Category Chips
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: _categories.map((cat) {
                    final isSelected = cat == _selectedCategory;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(cat),
                        selected: isSelected,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _selectedCategory = cat;
                              _expandedPhraseId = null;
                            });
                          }
                        },
                        selectedColor: AppColors.primaryGreen,
                        backgroundColor: Colors.white,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                          side: BorderSide(
                            color: isSelected
                                ? AppColors.primaryGreen
                                : AppColors.borderMedium,
                            width: 1.5,
                          ),
                        ),
                        showCheckmark: false,
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),

            // Phrase Cards List
            Expanded(
              child: phrases.isEmpty
                  ? const Center(
                      child: Text(
                        'No phrases in this category yet.',
                        style: TextStyle(fontSize: 15, color: AppColors.textMuted),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      itemCount: phrases.length,
                      itemBuilder: (context, index) {
                        final phrase = phrases[index];
                        final isExpanded = _expandedPhraseId == phrase.id;
                        final isPlaying = _playingPhraseId == phrase.id;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: AppColors.borderLight, width: 1.5),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Phrase header
                              InkWell(
                                onTap: () {
                                  setState(() {
                                    _expandedPhraseId =
                                        isExpanded ? null : phrase.id;
                                  });
                                },
                                borderRadius: BorderRadius.circular(16),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 14),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              phrase.subanen,
                                              style: const TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              phrase.category.toUpperCase(),
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.6,
                                                color: AppColors.textMuted,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        isExpanded
                                            ? Icons.keyboard_arrow_up
                                            : Icons.keyboard_arrow_down,
                                        color: AppColors.textMuted,
                                        size: 24,
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Expanded Body
                              if (isExpanded)
                                Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: const BoxDecoration(
                                    color: AppColors.background,
                                    borderRadius: BorderRadius.only(
                                      bottomLeft: Radius.circular(14),
                                      bottomRight: Radius.circular(14),
                                    ),
                                    border: Border(
                                      top: BorderSide(color: AppColors.borderSubtle),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  'FILIPINO',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.6,
                                                    color: AppColors.textMuted,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  phrase.filipino,
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    color: AppColors.textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  'ENGLISH',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.6,
                                                    color: AppColors.textMuted,
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  phrase.english,
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    color: AppColors.textPrimary,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 14),

                                      // Actions row
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          // Play Audio Button
                                          OutlinedButton.icon(
                                            onPressed: () => _togglePlay(phrase.id),
                                            icon: Icon(
                                              isPlaying ? Icons.pause : Icons.play_arrow,
                                              size: 18,
                                              color: AppColors.primaryGreen,
                                            ),
                                            label: Text(
                                              isPlaying ? 'Playing...' : 'Play audio',
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.primaryGreen,
                                              ),
                                            ),
                                            style: OutlinedButton.styleFrom(
                                              backgroundColor: Colors.white,
                                              side: const BorderSide(
                                                color: AppColors.primaryGreen,
                                                width: 1.5,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(999),
                                              ),
                                            ),
                                          ),

                                          // Save Phrase Button
                                          ElevatedButton.icon(
                                            onPressed: () {
                                              widget.appState.toggleSavePhrase(phrase.id);
                                              setState(() {});
                                            },
                                            icon: Icon(
                                              phrase.isSaved ? Icons.bookmark : Icons.bookmark_border,
                                              size: 18,
                                            ),
                                            label: Text(
                                              phrase.isSaved ? 'Saved' : 'Save phrase',
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor: phrase.isSaved
                                                  ? AppColors.primaryGreen
                                                  : Colors.white,
                                              foregroundColor: phrase.isSaved
                                                  ? Colors.white
                                                  : AppColors.primaryGreen,
                                              side: const BorderSide(
                                                color: AppColors.primaryGreen,
                                                width: 1.5,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(999),
                                              ),
                                              elevation: 0,
                                            ),
                                          ),

                                          // Look up button
                                          OutlinedButton(
                                            onPressed: () {
                                              final match = widget.appState.findVerifiedEntry(phrase.subanen) ??
                                                  LexiconEntry(
                                                    id: 'phrase-${phrase.id}',
                                                    subanen: phrase.subanen,
                                                    phonetic: phrase.phonetic,
                                                    filipino: phrase.filipino,
                                                    english: phrase.english,
                                                    partOfSpeech: 'Everyday Phrase',
                                                    meaning: 'Common expression in the ${phrase.category} category.',
                                                    isVerified: true,
                                                    status: EntryStatus.verified,
                                                  );
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (context) => ResultVerifiedScreen(
                                                    entry: match,
                                                    appState: widget.appState,
                                                  ),
                                                ),
                                              );
                                            },
                                            style: OutlinedButton.styleFrom(
                                              backgroundColor: Colors.white,
                                              side: const BorderSide(
                                                color: AppColors.primaryGreen,
                                                width: 1.5,
                                              ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius: BorderRadius.circular(999),
                                              ),
                                            ),
                                            child: const Text(
                                              'Look up',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.primaryGreen,
                                              ),
                                            ),
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.copy, size: 20, color: AppColors.textMuted),
                                            tooltip: 'Copy phrase',
                                            onPressed: () {
                                              Clipboard.setData(ClipboardData(
                                                text: '${phrase.subanen} (${phrase.filipino} / ${phrase.english})',
                                              ));
                                              widget.appState.showToast('Copied "${phrase.subanen}" to clipboard');
                                            },
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
