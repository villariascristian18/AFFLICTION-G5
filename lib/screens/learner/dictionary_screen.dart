import 'package:flutter/material.dart';
import '../../data/tagalog_bridge.dart';
import '../../models/lexicon_entry.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/subalingua_logo.dart';
import 'result_verified_screen.dart';

class DictionaryScreen extends StatefulWidget {
  final AppState appState;
  final bool isTab;

  const DictionaryScreen({
    super.key,
    required this.appState,
    this.isTab = false,
  });

  @override
  State<DictionaryScreen> createState() => _DictionaryScreenState();
}

class _DictionaryScreenState extends State<DictionaryScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String _selectedLetter = 'All';

  static const List<String> _letters = [
    'All', 'A', 'B', 'D', 'E', 'G', 'I', 'K', 'L', 'M', 'N', 'O', 'P', 'S', 'T', 'U', 'W', 'Y',
  ];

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
    final next = _searchController.text.trim();
    if (next == _query) return;
    setState(() {
      _query = next;
    });
  }

  bool _matchesCategory(LexiconEntry entry, String filter) {
    switch (filter) {
      case 'Noun':
      case 'Verb':
      case 'Adjective':
      case 'Adverb':
      case 'Pronoun':
      case 'Particle':
        return entry.partOfSpeech.toLowerCase() == filter.toLowerCase();
      case 'Community':
        return entry.submittedBy != 'SIL Central Subanen Dictionary';
      default:
        return true;
    }
  }

  List<LexiconEntry> _buildFilteredEntries() {
    final activeFilter = widget.appState.selectedDialect;
    final lowerQuery = _query.toLowerCase();
    final tagalogGlosses =
        lowerQuery.isNotEmpty ? TagalogBridge.expandToEnglish(lowerQuery) : const <String>[];

    final list = widget.appState.lexicon.where((entry) {
      if (!_matchesCategory(entry, activeFilter)) return false;

      if (_selectedLetter != 'All') {
        final cleanHead = entry.subanen.trim().replaceFirst(RegExp(r'^[\*\-]+'), '');
        if (cleanHead.isEmpty ||
            cleanHead[0].toUpperCase() != _selectedLetter) {
          return false;
        }
      }

      if (lowerQuery.isNotEmpty) {
        final engLower = entry.english.toLowerCase();
        final subLower = entry.subanen.toLowerCase();
        final filLower = entry.filipino.toLowerCase();
        final tagalogMatch = tagalogGlosses.isNotEmpty &&
            tagalogGlosses.any(
              (g) => RegExp(r'\b' + RegExp.escape(g) + r'\b').hasMatch(engLower),
            );
        return subLower.contains(lowerQuery) ||
            engLower.contains(lowerQuery) ||
            filLower.contains(lowerQuery) ||
            tagalogMatch;
      }
      return true;
    }).toList();

    list.sort((a, b) {
      final ka = a.subanen.toLowerCase().replaceFirst(RegExp(r'^[\*\-]+'), '');
      final kb = b.subanen.toLowerCase().replaceFirst(RegExp(r'^[\*\-]+'), '');
      return ka.compareTo(kb);
    });
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final entries = _buildFilteredEntries();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Container(
        decoration: AppTheme.pageBackground(context),
        child: SafeArea(
          child: Column(
            children: [
              // Top Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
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
                        'Subanen Dictionary',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.softLavenderSurface,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${entries.length} words',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primaryPurple,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Search Bar (Subanen, English, or Tagalog -> returns Subanen word)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.glassFill(context, opacity: 0.86),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: AppTheme.glassBorder(context),
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search_rounded,
                        color: AppColors.textMuted,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          style: const TextStyle(
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Search English, Tagalog, or Subanen...',
                            hintStyle: TextStyle(
                              fontSize: 14,
                              color: AppColors.textMuted,
                            ),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            filled: false,
                            contentPadding: EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                      if (_query.isNotEmpty)
                        InkWell(
                          onTap: () => _searchController.clear(),
                          child: const Icon(
                            Icons.close_rounded,
                            color: AppColors.textMuted,
                            size: 18,
                          ),
                        ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 10),

              // Part of Speech / Community Filter Chips
              SizedBox(
                height: 34,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  scrollDirection: Axis.horizontal,
                  itemCount: AppState.dialectFilters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final filter = AppState.dialectFilters[index];
                    final isSelected = state.selectedDialect == filter;
                    return InkWell(
                      onTap: () {
                        setState(() {
                          state.setSelectedDialect(filter);
                        });
                      },
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primaryPurple
                              : AppTheme.glassFill(context, opacity: 0.85),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primaryPurple
                                : AppTheme.glassBorder(context),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          filter,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? Colors.white
                                : AppTheme.textPrimary(context),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 8),

              // A-Z Quick Filter Bar
              SizedBox(
                height: 32,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  scrollDirection: Axis.horizontal,
                  itemCount: _letters.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, index) {
                    final letter = _letters[index];
                    final isSelected = _selectedLetter == letter;
                    return InkWell(
                      onTap: () {
                        setState(() {
                          _selectedLetter = letter;
                        });
                      },
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primaryPurple
                              : AppTheme.glassFill(context, opacity: 0.85),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primaryPurple
                                : AppTheme.glassBorder(context),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          letter,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? Colors.white
                                : AppTheme.textPrimary(context),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 10),

              // Virtualized Dictionary List
              Expanded(
                child: entries.isEmpty
                    ? const Center(
                        child: Text(
                          'No matching Subanen words found.',
                          style: TextStyle(
                            fontSize: 15,
                            color: AppColors.textMuted,
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                        itemCount: entries.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final entry = entries[index];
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
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: AppTheme.glassFill(context, opacity: 0.84),
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: AppTheme.glassBorder(context),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                entry.subanen,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 17,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppTheme.textPrimary(context),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: AppTheme.softSurface(context),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: Text(
                                                entry.partOfSpeech,
                                                style: const TextStyle(
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                  color:
                                                      AppColors.primaryPurple,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          entry.english,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: AppTheme.textBody(context),
                                            height: 1.35,
                                          ),
                                        ),
                                        if (entry.filipino.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            'Tagalog: ${entry.filipino}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.verifiedGreen,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: AppColors.textMuted,
                                    size: 20,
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
