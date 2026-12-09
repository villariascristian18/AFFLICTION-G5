import 'package:flutter/material.dart';

import '../../models/lexicon_entry.dart';
import '../../models/user_profile.dart';
import '../../services/firebase_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/subalingua_logo.dart';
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

  bool _matchesTab(LexiconEntry entry, String tab) {
    return switch (tab) {
      'AI Suggestions' => entry.isAiSuggestion && !entry.isCorrectionSuggestion,
      'Corrections' => entry.isCorrectionSuggestion,
      'Words' =>
        !entry.isAiSuggestion &&
            !entry.isCorrectionSuggestion &&
            !entry.subanen.contains(' '),
      'Phrases' =>
        !entry.isAiSuggestion &&
            !entry.isCorrectionSuggestion &&
            entry.subanen.contains(' '),
      _ => true,
    };
  }

  Future<void> _deleteUserPost(LexiconEntry entry) async {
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
    if (!mounted || !deleted) return;
    if (_selectedEntry?.id == entry.id) {
      setState(() => _selectedEntry = null);
    }
  }

  Future<void> _aiCheckCurrentEntry() async {
    final entry = _selectedEntry;
    if (entry == null || _isAiChecking) return;
    setState(() => _isAiChecking = true);
    final aiEntry = await widget.appState.searchWithAi(entry.subanen);
    if (!mounted) return;
    if (aiEntry == null) {
      setState(() => _isAiChecking = false);
      return;
    }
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

  Future<void> _approveCurrentEntry() async {
    if (_selectedEntry == null) return;
    final approved = await widget.appState.approveEntry(
      _selectedEntry!.id,
      filipino: _filipinoEditController.text.trim(),
      english: _englishEditController.text.trim(),
      notes: _notesController.text.trim(),
    );
    if (!mounted || !approved) return;

    setState(() {
      if (widget.appState.pendingReviewQueue.isNotEmpty) {
        _selectEntry(widget.appState.pendingReviewQueue.first);
      } else {
        _selectedEntry = null;
      }
    });
  }

  Future<void> _rejectCurrentEntry() async {
    if (_selectedEntry == null) return;
    final rejected = await widget.appState.rejectEntry(
      _selectedEntry!.id,
      _notesController.text.trim().isEmpty
          ? 'Needs clarification from native speaker'
          : _notesController.text.trim(),
    );
    if (!mounted || !rejected) return;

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
    final queue = state.pendingReviewQueue
        .where((entry) => _matchesTab(entry, _selectedTab))
        .where((e) {
          if (_searchQuery.isEmpty) return true;
          return e.subanen.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              e.submittedBy.toLowerCase().contains(_searchQuery.toLowerCase());
        })
        .toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.darkForest,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SubaLinguaLogo(size: 32),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Reviewer Queue',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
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
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 8,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: AppColors.borderMedium,
                            ),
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
                    'Approved entries',
                    '${state.approvedEntryCount}',
                    AppColors.verifiedGreen,
                  ),
                  _buildStatTile(
                    'Corrections',
                    '${state.correctionPendingCount}',
                    AppColors.primaryPurple,
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Filter Tabs
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children:
                      [
                        'All',
                        'Words',
                        'Phrases',
                        'Corrections',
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
                                  if (_selectedEntry != null &&
                                      !_matchesTab(_selectedEntry!, tab)) {
                                    _selectedEntry = null;
                                  }
                                });
                              }
                            },
                            selectedColor: AppColors.primaryGreen,
                            backgroundColor: Colors.white,
                            labelStyle: TextStyle(
                              color: isSelected
                                  ? Colors.white
                                  : AppColors.textPrimary,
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
                        separatorBuilder: (_, _) => const Divider(
                          color: AppColors.borderSubtle,
                          height: 1,
                        ),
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
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                  if (state.currentUser.role ==
                                          UserRole.admin &&
                                      !item.isCorrectionSuggestion)
                                    IconButton(
                                      tooltip: 'Delete community post',
                                      onPressed: () => _deleteUserPost(item),
                                      icon: const Icon(
                                        Icons.delete_outline,
                                        color: AppColors.alertRed,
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
                    border: Border.all(
                      color: AppColors.borderLight,
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _selectedEntry!.isCorrectionSuggestion
                            ? 'TRANSLATION CORRECTION'
                            : 'REVIEWING ENTRY',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.6,
                          color: _selectedEntry!.isCorrectionSuggestion
                              ? AppColors.primaryPurple
                              : AppColors.deepTerracotta,
                        ),
                      ),
                      if (_selectedEntry!.isCorrectionSuggestion) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.lightForest,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Current translation',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Filipino: ${_selectedEntry!.originalFilipino}',
                                style: const TextStyle(
                                  color: AppColors.textBody,
                                ),
                              ),
                              Text(
                                'English: ${_selectedEntry!.originalEnglish}',
                                style: const TextStyle(
                                  color: AppColors.textBody,
                                ),
                              ),
                              if (_selectedEntry!.reviewerNotes?.isNotEmpty ==
                                  true) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Contributor note: '
                                  '${_selectedEntry!.reviewerNotes}',
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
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
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.person_outline,
                                  size: 16,
                                  color: AppColors.textMuted,
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    'Submitted by '
                                    '${_selectedEntry!.submittedBy}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (!_selectedEntry!.isCorrectionSuggestion) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Icon(
                              _selectedEntry!.consentGiven
                                  ? Icons.verified_user_outlined
                                  : Icons.warning_amber_rounded,
                              size: 16,
                              color: _selectedEntry!.consentGiven
                                  ? AppColors.verifiedGreen
                                  : AppColors.alertRed,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _selectedEntry!.consentGiven
                                  ? 'Consent recorded'
                                  : 'Consent not recorded',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _selectedEntry!.consentGiven
                                    ? AppColors.verifiedGreen
                                    : AppColors.alertRed,
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),

                      // Filipino Translation Field
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        children: [
                          const Text(
                            'Filipino translation',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 4,
                            children: [
                              TextButton.icon(
                                onPressed: _isAiChecking
                                    ? null
                                    : _aiCheckCurrentEntry,
                                icon: _isAiChecking
                                    ? const SizedBox(
                                        width: 12,
                                        height: 12,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.auto_awesome, size: 15),
                                label: const Text('AI Check'),
                              ),
                              TextButton(
                                onPressed: () {
                                  setState(() {
                                    _isEditingTranslations =
                                        !_isEditingTranslations;
                                  });
                                },
                                child: Text(
                                  _isEditingTranslations ? 'Done' : 'Edit',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      if (_isEditingTranslations)
                        TextField(
                          controller: _filipinoEditController,
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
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
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (_isEditingTranslations)
                        TextField(
                          controller: _englishEditController,
                          decoration: const InputDecoration(
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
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
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      if (_selectedEntry!.hasAudio)
                        AudioPronunciationPlayer(
                          durationSeconds: _selectedEntry!.audioDurationSeconds,
                          audioDataLoader: _selectedEntry!.audioId == null
                              ? null
                              : () => FirebaseService.fetchCommunityAudio(
                                  _selectedEntry!.audioId!,
                                ),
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
                            style: TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      const SizedBox(height: 16),

                      // Reviewer Notes
                      const Text(
                        'Reviewer notes',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _notesController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          hintText: 'Add a correction or comment',
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Action Buttons: Approve vs Reject
                      if (widget.appState.currentUser.role != UserRole.admin)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Only admins can approve or reject '
                            '${_selectedEntry!.isCorrectionSuggestion ? 'corrections' : 'community posts'}.',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 48,
                              child: OutlinedButton(
                                onPressed:
                                    widget.appState.currentUser.role ==
                                        UserRole.admin
                                    ? _rejectCurrentEntry
                                    : null,
                                style: OutlinedButton.styleFrom(
                                  side: const BorderSide(
                                    color: AppColors.alertRed,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                                child: Text(
                                  _selectedEntry!.isCorrectionSuggestion
                                      ? 'Reject correction'
                                      : 'Reject entry',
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
                                onPressed:
                                    widget.appState.currentUser.role ==
                                        UserRole.admin
                                    ? _approveCurrentEntry
                                    : null,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primaryGreen,
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  elevation: 0,
                                ),
                                child: Text(
                                  _selectedEntry!.isCorrectionSuggestion
                                      ? 'Apply correction'
                                      : 'Approve as Verified',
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
              title: const Text(
                'Review queue',
                style: TextStyle(color: Colors.white),
              ),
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
              leading: const Icon(
                Icons.check_circle_outline,
                color: Colors.white70,
              ),
              title: const Text(
                'Approved',
                style: TextStyle(color: Colors.white70),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        ReviewerApprovedScreen(appState: state),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.cancel_outlined, color: Colors.white70),
              title: const Text(
                'Rejected',
                style: TextStyle(color: Colors.white70),
              ),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        ReviewerRejectedScreen(appState: state),
                  ),
                );
              },
            ),
            const Spacer(),
            const Divider(color: Color(0xFF2E5A47)),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.white70),
              title: const Text(
                'Sign out',
                style: TextStyle(color: Colors.white70),
              ),
              onTap: () async {
                await state.signOut();
                if (!mounted) return;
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
