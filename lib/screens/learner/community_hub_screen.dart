import 'package:flutter/material.dart';

import '../../models/lexicon_entry.dart';
import '../../models/user_profile.dart';
import '../../services/firebase_service.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/audio_player_widget.dart';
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
  final _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedFilter = 'All';
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    widget.appState.addListener(_onAppStateChanged);
    _scheduleRefreshPosts();
  }

  @override
  void didUpdateWidget(covariant CommunityHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.appState != widget.appState) {
      oldWidget.appState.removeListener(_onAppStateChanged);
      widget.appState.addListener(_onAppStateChanged);
      _scheduleRefreshPosts();
    }
  }

  @override
  void dispose() {
    widget.appState.removeListener(_onAppStateChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _onAppStateChanged() {
    if (mounted) setState(() {});
  }

  void _scheduleRefreshPosts() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refreshPosts();
    });
  }

  Future<void> _refreshPosts() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    await widget.appState.syncCommunityFromFirebase();
    if (!mounted) return;
    setState(() => _isRefreshing = false);
  }

  List<LexiconEntry> _filteredPosts(List<LexiconEntry> posts) {
    return posts.where((entry) {
      final matchesFilter = switch (_selectedFilter) {
        'Words' => !entry.subanen.contains(' '),
        'Phrases' => entry.subanen.contains(' '),
        'With audio' => entry.hasAudio && entry.audioId?.isNotEmpty == true,
        _ => true,
      };
      final query = _searchQuery.trim().toLowerCase();
      final matchesQuery =
          query.isEmpty ||
          [
            entry.subanen,
            entry.phonetic,
            entry.filipino,
            entry.english,
            entry.meaning,
            entry.submittedBy,
          ].any((value) => value.toLowerCase().contains(query));
      return matchesFilter && matchesQuery;
    }).toList();
  }

  Future<void> _editPost(LexiconEntry entry) async {
    final subanen = TextEditingController(text: entry.subanen);
    final phonetic = TextEditingController(text: entry.phonetic);
    final filipino = TextEditingController(text: entry.filipino);
    final english = TextEditingController(text: entry.english);
    final meaning = TextEditingController(text: entry.meaning);
    final formKey = GlobalKey<FormState>();
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Edit community post'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _editField('Subanen', subanen, required: true),
                  _editField('Pronunciation', phonetic),
                  _editField('Filipino', filipino, required: true),
                  _editField('English', english, required: true),
                  _editField('Meaning / notes', meaning, maxLines: 3),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState?.validate() ?? false) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Save changes'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      final updated = await widget.appState.updateApprovedEntry(
        entry.copyWith(
          subanen: subanen.text.trim(),
          phonetic: phonetic.text.trim(),
          filipino: filipino.text.trim(),
          english: english.text.trim(),
          meaning: meaning.text.trim(),
        ),
      );
      if (mounted && updated) setState(() {});
    } finally {
      subanen.dispose();
      phonetic.dispose();
      filipino.dispose();
      english.dispose();
      meaning.dispose();
    }
  }

  Widget _editField(
    String label,
    TextEditingController controller, {
    bool required = false,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        decoration: InputDecoration(labelText: label),
        validator: required
            ? (value) => value == null || value.trim().isEmpty
                  ? '$label is required.'
                  : null
            : null,
      ),
    );
  }

  Future<void> _confirmDelete(LexiconEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete community post?'),
        content: Text(
          entry.hasAudio
              ? 'Delete “${entry.subanen}” and its recorded audio from Firebase? This cannot be undone.'
              : 'Delete “${entry.subanen}” from the Community Hub? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.alertRed),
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
    final visiblePosts = _filteredPosts(posts);
    final pendingCount = state.pendingCount;
    final isAdmin = state.currentUser.role == UserRole.admin;
    final statusItems = <Widget>[
      if (_isRefreshing && posts.isNotEmpty) const LinearProgressIndicator(),
      if (state.communitySyncError != null && posts.isNotEmpty)
        _syncErrorBanner(state.communitySyncError!),
    ];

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
                            color: AppTheme.glassFill(context),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppTheme.glassBorder(context),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.arrow_back,
                            color: AppTheme.textPrimary(context),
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
                    if (isAdmin)
                      Container(
                        decoration: BoxDecoration(
                          color: AppTheme.glassFill(context, opacity: 0.82),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AppTheme.glassBorder(context),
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
                          label: Text('Review ($pendingCount)'),
                        ),
                      ),
                  ],
                ),
              ),

              if (!isAdmin)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.softSurface(context),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Share a Subanen word',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary(context),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Add meaning and translations. Your post will be reviewed before publishing.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textBody(context),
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
                                builder: (_) =>
                                    ContributeScreen(appState: state),
                              ),
                            );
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

              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: InputDecoration(
                    hintText: 'Search words, translations, or contributors',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                            icon: const Icon(Icons.close),
                          ),
                    filled: true,
                    fillColor: AppTheme.glassFill(context, opacity: 0.88),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppTheme.glassBorder(context),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: AppTheme.glassBorder(context),
                      ),
                    ),
                  ),
                ),
              ),

              SizedBox(
                height: 48,
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  scrollDirection: Axis.horizontal,
                  children: ['All', 'Words', 'Phrases', 'With audio'].map((
                    filter,
                  ) {
                    final selected = _selectedFilter == filter;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(filter),
                        selected: selected,
                        showCheckmark: false,
                        onSelected: (_) =>
                            setState(() => _selectedFilter = filter),
                        selectedColor: AppColors.primaryGreen,
                        backgroundColor: AppTheme.glassFill(context),
                        labelStyle: TextStyle(
                          color: selected
                              ? Colors.white
                              : AppTheme.textPrimary(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              Expanded(
                child: _isRefreshing && posts.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : RefreshIndicator(
                        onRefresh: _refreshPosts,
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                          itemCount:
                              statusItems.length +
                              (visiblePosts.isEmpty ? 1 : visiblePosts.length),
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            if (index < statusItems.length) {
                              return statusItems[index];
                            }
                            if (visiblePosts.isEmpty) {
                              return ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 180,
                                ),
                                child: Center(
                                  child: _emptyState(
                                    posts: posts,
                                    error: state.communitySyncError,
                                  ),
                                ),
                              );
                            }
                            final entry =
                                visiblePosts[index - statusItems.length];
                            return _buildPostCard(entry, state, isAdmin);
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _emptyState({
    required List<LexiconEntry> posts,
    required String? error,
  }) {
    final String title;
    final String message;
    final IconData icon;
    if (error != null && posts.isEmpty) {
      title = 'Could not load community posts';
      message = 'Check your connection, then refresh to try again.';
      icon = Icons.cloud_off_outlined;
    } else if (posts.isEmpty) {
      title = 'No verified posts yet';
      message = 'Be the first to share a Subanen word with the community.';
      icon = Icons.forum_outlined;
    } else {
      title = 'No matching posts';
      message = 'Try a different search or filter.';
      icon = Icons.search_off_rounded;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 34, color: AppTheme.textMuted(context)),
        const SizedBox(height: 8),
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: AppTheme.textPrimary(context),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppTheme.textMuted(context)),
        ),
        if (error != null && posts.isEmpty) ...[
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: _isRefreshing ? null : _refreshPosts,
            icon: const Icon(Icons.refresh),
            label: const Text('Try again'),
          ),
        ],
      ],
    );
  }

  Widget _syncErrorBanner(String error) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.alertRed.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Icon(Icons.cloud_off_outlined, color: AppColors.alertRed),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  error,
                  style: TextStyle(color: AppTheme.textBody(context)),
                ),
              ),
              TextButton(
                onPressed: _isRefreshing ? null : _refreshPosts,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPostCard(LexiconEntry entry, AppState state, bool isAdmin) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  ResultVerifiedScreen(entry: entry, appState: state),
            ),
          );
        },
        borderRadius: BorderRadius.circular(18),
        child: Ink(
          decoration: BoxDecoration(
            color: AppTheme.glassFill(context, opacity: 0.92),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppTheme.glassBorder(context)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.subanen,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.textPrimary(context),
                        ),
                      ),
                    ),
                    const VerifiedPill(compact: true),
                    if (isAdmin)
                      PopupMenuButton<_CommunityPostAction>(
                        tooltip: 'Manage post',
                        onSelected: (action) {
                          switch (action) {
                            case _CommunityPostAction.edit:
                              _editPost(entry);
                              break;
                            case _CommunityPostAction.delete:
                              _confirmDelete(entry);
                              break;
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(
                            value: _CommunityPostAction.edit,
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined),
                                SizedBox(width: 12),
                                Text('Edit post'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: _CommunityPostAction.delete,
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline),
                                SizedBox(width: 12),
                                Text(
                                  'Delete post',
                                  style: TextStyle(color: AppColors.alertRed),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                if (entry.phonetic.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    entry.phonetic,
                    style: TextStyle(
                      color: AppTheme.textMuted(context),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
                if (entry.meaning.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    entry.meaning,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppTheme.textBody(context),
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
                        label: 'Filipino: ${entry.filipino}',
                        bg: AppColors.verifiedGreen.withValues(alpha: 0.12),
                        fg: AppTheme.isDark(context)
                            ? const Color(0xFF72E0B0)
                            : AppColors.verifiedGreen,
                      ),
                    if (entry.english.isNotEmpty)
                      _TagChip(
                        label: 'English: ${entry.english}',
                        bg: AppColors.primaryPurple.withValues(alpha: 0.12),
                        fg: AppTheme.isDark(context)
                            ? const Color(0xFFB7C0FF)
                            : AppColors.primaryPurple,
                      ),
                  ],
                ),
                if (entry.hasAudio && entry.audioId?.isNotEmpty == true) ...[
                  const SizedBox(height: 12),
                  AudioPronunciationPlayer(
                    durationSeconds: entry.audioDurationSeconds,
                    audioDataLoader: () =>
                        FirebaseService.fetchCommunityAudio(entry.audioId!),
                  ),
                ],
                const SizedBox(height: 8),
                Text(
                  'Posted by ${entry.submittedBy} • Verified by Admin',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted(context),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _CommunityPostAction { edit, delete }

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
