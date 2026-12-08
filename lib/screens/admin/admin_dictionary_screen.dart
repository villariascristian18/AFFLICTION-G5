import 'package:flutter/material.dart';

import '../../models/lexicon_entry.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

class AdminDictionaryScreen extends StatefulWidget {
  final AppState appState;

  const AdminDictionaryScreen({super.key, required this.appState});

  @override
  State<AdminDictionaryScreen> createState() => _AdminDictionaryScreenState();
}

class _AdminDictionaryScreenState extends State<AdminDictionaryScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadEntries();
  }

  Future<void> _loadEntries() async {
    await widget.appState.syncCommunityFromFirebase();
    await widget.appState.refreshDictionary();
    if (mounted) setState(() => _isLoading = false);
  }

  List<LexiconEntry> get _entries => widget.appState.lexicon
      .where(
        (entry) =>
            entry.status == EntryStatus.verified &&
            !entry.isCorrectionSuggestion &&
            (_query.isEmpty ||
                entry.subanen.toLowerCase().contains(_query) ||
                entry.filipino.toLowerCase().contains(_query) ||
                entry.english.toLowerCase().contains(_query)),
      )
      .toList();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _editEntry(LexiconEntry entry) async {
    final subanen = TextEditingController(text: entry.subanen);
    final filipino = TextEditingController(text: entry.filipino);
    final english = TextEditingController(text: entry.english);
    final phonetic = TextEditingController(text: entry.phonetic);
    final meaning = TextEditingController(text: entry.meaning);
    try {
      final updated = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Edit approved word'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _EditField(label: 'Subanen', controller: subanen),
                _EditField(label: 'Filipino', controller: filipino),
                _EditField(label: 'English', controller: english),
                _EditField(label: 'Pronunciation', controller: phonetic),
                _EditField(
                  label: 'Meaning / notes',
                  controller: meaning,
                  maxLines: 3,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Save changes'),
            ),
          ],
        ),
      );
      if (updated != true || !mounted) return;
      final values = [
        subanen.text.trim(),
        filipino.text.trim(),
        english.text.trim(),
      ];
      if (values.any((value) => value.isEmpty)) {
        widget.appState.showToast(
          'Subanen, Filipino, and English fields are required.',
        );
        return;
      }
      final saved = await widget.appState.updateApprovedEntry(
        entry.copyWith(
          subanen: values[0],
          filipino: values[1],
          english: values[2],
          phonetic: phonetic.text.trim(),
          meaning: meaning.text.trim(),
        ),
      );
      if (mounted && saved) setState(() {});
    } finally {
      subanen.dispose();
      filipino.dispose();
      english.dispose();
      phonetic.dispose();
      meaning.dispose();
    }
  }

  Future<void> _deleteEntry(LexiconEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete approved word?'),
        content: Text(
          'Remove "${entry.subanen}" from the approved dictionary? '
          'This cannot be undone.',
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
    final deleted = await widget.appState.deleteApprovedEntry(entry.id);
    if (mounted && deleted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.darkForest,
        foregroundColor: Colors.white,
        title: const Text(
          'Manage approved words',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: TextField(
                controller: _searchController,
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'Search approved words',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: AppColors.borderLight),
                  ),
                ),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : entries.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No approved words match your search.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textMuted),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: entries.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final entry = entries[index];
                        return Container(
                          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.borderLight,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      entry.subanen,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${entry.filipino} • ${entry.english}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: 'Edit approved word',
                                onPressed: () => _editEntry(entry),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  color: AppColors.primaryPurple,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Delete approved word',
                                onPressed: () => _deleteEntry(entry),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: AppColors.alertRed,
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

class _EditField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final int maxLines;

  const _EditField({
    required this.label,
    required this.controller,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: AppColors.background,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );
  }
}
