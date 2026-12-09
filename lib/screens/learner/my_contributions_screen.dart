import 'package:flutter/material.dart';

import '../../models/lexicon_entry.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/status_pill.dart';
import '../contribute/contribute_screen.dart';

class MyContributionsScreen extends StatefulWidget {
  final AppState appState;

  const MyContributionsScreen({super.key, required this.appState});

  @override
  State<MyContributionsScreen> createState() => _MyContributionsScreenState();
}

class _MyContributionsScreenState extends State<MyContributionsScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String _statusFilter = 'All';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<LexiconEntry> _filtered(List<LexiconEntry> all) {
    final q = _query.trim().toLowerCase();
    return all.where((entry) {
      final statusMatch = switch (_statusFilter) {
        'Pending' => entry.status == EntryStatus.pending,
        'Verified' => entry.status == EntryStatus.verified,
        'Returned' => entry.status == EntryStatus.rejected,
        _ => true,
      };
      if (!statusMatch) return false;
      if (q.isEmpty) return true;
      return entry.subanen.toLowerCase().contains(q) ||
          entry.filipino.toLowerCase().contains(q) ||
          entry.english.toLowerCase().contains(q);
    }).toList();
  }

  Future<void> _editContribution(LexiconEntry entry) async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ContributeScreen(appState: widget.appState, initialEntry: entry),
      ),
    );
    if (updated == true && mounted) setState(() {});
  }

  Future<void> _deleteContribution(LexiconEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete submission?'),
        content: Text('Remove "${entry.subanen}" from your submissions?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.alertRed),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await widget.appState.deleteOwnContribution(entry.id);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final allContributions = widget.appState.myContributions;
    final contributions = _filtered(allContributions);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Container(
        decoration: AppTheme.pageBackground(context),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                child: Row(
                  children: [
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppTheme.glassFill(context, opacity: 0.85),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppTheme.glassBorder(context),
                          ),
                        ),
                        child: Icon(
                          Icons.arrow_back,
                          color: AppTheme.textPrimary(context),
                          size: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'My Contributions',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary(context),
                            ),
                          ),
                          Text(
                            '${allContributions.length} submitted words',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.textMuted(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () async {
                        await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                ContributeScreen(appState: widget.appState),
                          ),
                        );
                        if (mounted) setState(() {});
                      },
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Submit'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryPurple,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
                child: TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _query = value),
                  decoration: const InputDecoration(
                    hintText: 'Search your submissions...',
                    prefixIcon: Icon(Icons.search, size: 19),
                  ),
                ),
              ),
              SizedBox(
                height: 36,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  children: ['All', 'Pending', 'Verified', 'Returned'].map((
                    status,
                  ) {
                    final selected = _statusFilter == status;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(status),
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _statusFilter = status),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: contributions.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 64,
                                height: 64,
                                decoration: const BoxDecoration(
                                  color: AppColors.softLavenderSurface,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.volunteer_activism_outlined,
                                  size: 30,
                                  color: AppColors.primaryPurple,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                allContributions.isEmpty
                                    ? 'No contributions yet'
                                    : 'No matching submissions',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textPrimary(context),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Share a Subanen word with its Tagalog and English meaning. Admins verify submissions before publishing to the Community Hub.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppTheme.textMuted(context),
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 24),
                        itemCount: contributions.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final entry = contributions[index];
                          final canModify =
                              entry.status != EntryStatus.verified;
                          return Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppTheme.glassFill(context, opacity: 0.86),
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: AppTheme.glassBorder(context),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        entry.subanen,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.textPrimary(context),
                                        ),
                                      ),
                                    ),
                                    if (entry.status == EntryStatus.verified)
                                      const VerifiedPill(compact: true)
                                    else if (entry.status == EntryStatus.rejected)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFDECEC),
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                        ),
                                        child: const Text(
                                          'Needs revision',
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.alertRed,
                                          ),
                                        ),
                                      )
                                    else
                                      const PendingPill(compact: true),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  [entry.english, entry.filipino]
                                      .where((s) => s.isNotEmpty)
                                      .join('  •  '),
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppTheme.textBody(context),
                                  ),
                                ),
                                if (entry.reviewerNotes != null &&
                                    entry.reviewerNotes!.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Reviewer note: ${entry.reviewerNotes}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontStyle: FontStyle.italic,
                                      color: AppTheme.textMuted(context),
                                    ),
                                  ),
                                ],
                                if (canModify) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton.icon(
                                        onPressed: () =>
                                            _editContribution(entry),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 16,
                                        ),
                                        label: const Text('Edit'),
                                      ),
                                      TextButton.icon(
                                        onPressed: () =>
                                            _deleteContribution(entry),
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          size: 16,
                                          color: AppColors.alertRed,
                                        ),
                                        label: const Text(
                                          'Delete',
                                          style: TextStyle(
                                            color: AppColors.alertRed,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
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
