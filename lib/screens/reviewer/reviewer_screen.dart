import 'package:flutter/material.dart';
import '../../models/lexicon_entry.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/audio_player_widget.dart';
import '../../widgets/status_pill.dart';
import 'reviewer_approved_screen.dart';
import 'reviewer_rejected_screen.dart';

class ReviewerScreen extends StatefulWidget {
  final AppState appState;

  const ReviewerScreen({super.key, required this.appState});

  @override
  State<ReviewerScreen> createState() => _ReviewerScreenState();
}

class _ReviewerScreenState extends State<ReviewerScreen> {
  String _selectedTab = 'All';
  String _searchQuery = '';
  LexiconEntry? _selectedEntry;

  final _filipinoEditController = TextEditingController();
  final _englishEditController = TextEditingController();
  final _notesController = TextEditingController();
  bool _isEditingTranslations = false;
  bool _isAiChecking = false;

  Future<void> _aiCheckCurrentEntry() async {
    final entry = _selectedEntry;
    if (entry == null || _isAiChecking) return;
    setState(() => _isAiChecking = true);
    final aiEntry = await widget.appState.searchWithAi(entry.subanen);
    if (!mounted) return;
    setState(() {
      _isAiChecking = false;
      _isEditingTranslations = true;
      if (_filipinoEditController.text.trim().isEmpty) {
        _filipinoEditController.text = aiEntry.filipino;
      }
      if (_englishEditController.text.trim().isEmpty) {
        _englishEditController.text = aiEntry.english;
      }
      _notesController.text =
          'AI check: Filipino "${aiEntry.filipino}" / English "${aiEntry.english}"';
    });
    widget.appState.showToast('AI review note added.');
  }

  @override
  void initState() {
    super.initState();
    if (widget.appState.pendingReviewQueue.isNotEmpty) {
      _selectEntry(widget.appState.pendingReviewQueue.first);
    }
  }

  @override
  void dispose() {
    _filipinoEditController.dispose();
    _englishEditController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _selectEntry(LexiconEntry entry) {
    setState(() {
      _selectedEntry = entry;
      _filipinoEditController.text = entry.filipino;
      _englishEditController.text = entry.english;
      _notesController.text = entry.reviewerNotes ?? '';
      _isEditingTranslations = false;
    });
  }

  void _approveCurrentEntry() {
    if (_selectedEntry == null) return;
    widget.appState.approveEntry(
      _selectedEntry!.id,
      filipino: _filipinoEditController.text.trim(),
      english: _englishEditController.text.trim(),
      notes: _notesController.text.trim(),
    );

    setState(() {
      if (widget.appState.pendingReviewQueue.isNotEmpty) {
        _selectEntry(widget.appState.pendingReviewQueue.first);
      } else {
        _selectedEntry = null;
      }
    });
  }

  void _rejectCurrentEntry() {
    if (_selectedEntry == null) return;
    widget.appState.rejectEntry(
      _selectedEntry!.id,
      _notesController.text.trim().isEmpty
          ? 'Needs clarification from native speaker'
          : _notesController.text.trim(),
    );

    setState(() {
      if (widget.appState.pendingReviewQueue.isNotEmpty) {
        _selectEntry(widget.appState.pendingReviewQueue.first);
      } else {
        _selectedEntry = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final queue = state.pendingReviewQueue.where((e) {
      if (_selectedTab == 'AI Suggestions') return e.isAiSuggestion;
      if (_selectedTab == 'Words') return !e.subanen.contains(' ') && !e.isAiSuggestion;
      if (_selectedTab == 'Phrases') return e.subanen.contains(' ') && !e.isAiSuggestion;
      return true;
    }).where((e) {
      if (_searchQuery.isEmpty) return true;
      return e.subanen.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          e.submittedBy.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.darkForest,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.terracotta,
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: const Text(
                'S',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'Reviewer Queue',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Approved entries',
            icon: const Icon(Icons.check_circle_outline),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => ReviewerApprovedScreen(appState: state),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Switch to mobile app',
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
              // Search & New Entry
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: TextField(
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText: 'Search entries or contributors',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          contentPadding: const EdgeInsets.symmetric(vertical: 8),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(color: AppColors.borderMedium),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // 4 Stat Cards
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _buildStatTile(
                    'Pending review',
                    '${state.pendingCount}',
                    AppColors.terracotta,
                  ),
                  _buildStatTile(
                    'AI suggestions',
                    '${state.aiPendingCount}',
                    AppColors.terracotta,
                  ),
                  _buildStatTile(
                    'Approved today',
                    '${state.approvedTodayCount}',
                    AppColors.verifiedGreen,
                  ),
                  _buildStatTile('Contributors', '9', AppColors.textPrimary),
                ],
              ),
              const SizedBox(height: 16),

              // Filter Tabs
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    'All',
                    'Words',
                    'Phrases',
                    'AI Suggestions',
                  ].map((tab) {
                    final isSelected = tab == _selectedTab;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(tab),
                        selected: isSelected,
                        onSelected: (selected) {
                          if (selected) {
                            setState(() {
                              _selectedTab = tab;
                            });
                          }
                        },
                        selectedColor: AppColors.primaryGreen,
                        backgroundColor: Colors.white,
                        labelStyle: TextStyle(
                          color: isSelected ? Colors.white : AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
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
              const SizedBox(height: 14),

              // Entries List
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderLight, width: 1.5),
                ),
                child: queue.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(
                          child: Text(
                            'No entries match. Queue is up to date!',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: queue.length,
                        separatorBuilder: (_, _) =>
                            const Divider(color: AppColors.borderSubtle, height: 1),
                        itemBuilder: (context, index) {
                          final item = queue[index];
                          final isSelected = _selectedEntry?.id == item.id;

                          return InkWell(
                            onTap: () => _selectEntry(item),
                            child: Container(
                              color: isSelected
                                  ? AppColors.lightForest.withValues(alpha: 0.5)
                                  : Colors.transparent,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.subanen,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${item.filipino} • ${item.submittedBy}',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            color: AppColors.textMuted,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TypeBadge(
                                    label: item.typeLabel,
                                    isAi: item.isAiSuggestion,
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    item.timeAgo,
                                    style: const TextStyle(
                                      fontSize: 12,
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
              const SizedBox(height: 20),

              // Reviewing Detail Panel
              if (_selectedEntry != null) ...[
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.borderLight, width: 1.5),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'REVIEWING ENTRY',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: AppColors.deepTerracotta,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _selectedEntry!.subanen,
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          TypeBadge(
                            label: _selectedEntry!.typeLabel,
                            isAi: _selectedEntry!.isAiSuggestion,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Submitted by ${_selectedEntry!.submittedBy}',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Filipino Translation Field
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Filipino translation',
                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton.icon(
                                onPressed: _isAiChecking ? null : _aiCheckCurrentEntry,
                                icon: _isAiChecking
                                    ? const SizedBox(
                                        width: 12,
                                        height: 12,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : const Icon(Icons.auto_awesome, size: 15),
                                label: const Text('AI Check'),
                              ),
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    _isEditingTranslations = !_isEditingTranslations;
                                  });
                                },
                                child: Text(_isEditingTranslations ? 'Done' : 'Edit'),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (_isEditingTranslations)
                        TextField(
                          controller: _filipinoEditController,
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _filipinoEditController.text,
                            style: const TextStyle(fontSize: 15),
                          ),
                        ),
                      const SizedBox(height: 12),

                      // English Translation Field
                      const Text(
                        'English translation',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      if (_isEditingTranslations)
                        TextField(
                          controller: _englishEditController,
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _englishEditController.text,
                            style: const TextStyle(fontSize: 15),
                          ),
                        ),
                      const SizedBox(height: 16),

                      // Audio Section
                      const Text(
                        'Audio recording',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      if (_selectedEntry!.hasAudio)
                        AudioPronunciationPlayer(
                          durationSeconds: _selectedEntry!.audioDurationSeconds,
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.borderMedium,
                              style: BorderStyle.solid,
                            ),
                          ),
                          child: const Text(
                            'No recording attached yet.',
                            style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                          ),
                        ),
                      const SizedBox(height: 16),

                      // Reviewer Notes
                      const Text(
                        'Reviewer notes',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _notesController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          hintText: 'Add a correction or comment (optional)',
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Action Buttons: Approve vs Reject
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: OutlinedButton(
                                onPressed: _rejectCurrentEntry,
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(color: AppColors.alertRed),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                child: const Text(
                                  'Reject entry',
                                  style: TextStyle(
                                    color: AppColors.alertRed,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: ElevatedButton(
                                onPressed: _approveCurrentEntry,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primaryGreen,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  elevation: 0,
                                ),
                                child: const Text(
                                  'Approve as Verified',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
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
                    'Subanen Translate',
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
              leading: const Icon(Icons.queue, color: Colors.white),
              title: const Text('Review queue', style: TextStyle(color: Colors.white)),
              trailing: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.lightTerracottaBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${state.pendingCount}',
                  style: const TextStyle(
                    color: AppColors.darkTerracotta,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              onTap: () => Navigator.pop(context),
            ),
            ListTile(
              leading: const Icon(Icons.check_circle_outline, color: Colors.white70),
              title: const Text('Approved', style: TextStyle(color: Colors.white70)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ReviewerApprovedScreen(appState: state),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.cancel_outlined, color: Colors.white70),
              title: const Text('Rejected', style: TextStyle(color: Colors.white70)),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ReviewerRejectedScreen(appState: state),
                  ),
                );
              },
            ),
            const Spacer(),
            const Divider(color: Color(0xFF2E5A47)),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.white70),
              title: const Text('Sign out', style: TextStyle(color: Colors.white70)),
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
