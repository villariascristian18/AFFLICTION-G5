import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../models/lexicon_entry.dart';
import '../../services/firebase_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/audio_player_widget.dart';

class AdminRecordingsScreen extends StatefulWidget {
  const AdminRecordingsScreen({super.key});

  @override
  State<AdminRecordingsScreen> createState() => _AdminRecordingsScreenState();
}

class _AdminRecordingsScreenState extends State<AdminRecordingsScreen> {
  List<LexiconEntry> _recordings = const [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadRecordings();
  }

  Future<void> _loadRecordings() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final entries = await FirebaseService.fetchCommunityEntries();
      if (!mounted) return;
      setState(() {
        _recordings = entries
            .where(
              (entry) =>
                  entry.hasAudio &&
                  entry.audioId != null &&
                  entry.audioId!.isNotEmpty,
            )
            .toList();
        _isLoading = false;
      });
    } on FirebaseException catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage =
            'Could not load recordings: ${error.message ?? error.code}';
      });
    }
  }

  Color _statusColor(EntryStatus status) {
    return switch (status) {
      EntryStatus.verified => AppColors.verifiedGreen,
      EntryStatus.pending => AppColors.terracotta,
      EntryStatus.rejected => AppColors.textMuted,
    };
  }

  String _consentLabel(LexiconEntry entry) {
    if (!entry.consentGiven) return 'Consent not recorded — verify before use';
    final recordedAt = entry.consentRecordedAt;
    if (recordedAt == null) return 'Consent recorded';
    final local = recordedAt.toLocal();
    final date =
        '${local.year}-${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
    return 'Consent recorded $date';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.darkForest,
        foregroundColor: Colors.white,
        title: const Text(
          'Community recordings',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh recordings',
            onPressed: _isLoading ? null : _loadRecordings,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.lightForest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Only audio files currently stored with community entries are shown. '
                'New submissions record consent; older recordings may not have a consent record.',
                style: TextStyle(fontSize: 13, color: AppColors.darkSageText),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _errorMessage != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(_errorMessage!, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            FilledButton.icon(
                              onPressed: _loadRecordings,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Try again'),
                            ),
                          ],
                        ),
                      ),
                    )
                  : _recordings.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          'No community recordings are stored yet.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: _loadRecordings,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _recordings.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final entry = _recordings[index];
                          final statusColor = _statusColor(entry.status);
                          return Container(
                            padding: const EdgeInsets.all(16),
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
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        entry.subanen,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: statusColor.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        entry.status.name,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: statusColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Recorded by ${entry.submittedBy}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(
                                      entry.consentGiven
                                          ? Icons.verified_user_outlined
                                          : Icons.warning_amber_rounded,
                                      size: 16,
                                      color: entry.consentGiven
                                          ? AppColors.verifiedGreen
                                          : AppColors.alertRed,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        _consentLabel(entry),
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: entry.consentGiven
                                              ? AppColors.verifiedGreen
                                              : AppColors.alertRed,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                AudioPronunciationPlayer(
                                  durationSeconds: entry.audioDurationSeconds,
                                  audioDataLoader: () =>
                                      FirebaseService.fetchCommunityAudio(
                                        entry.audioId!,
                                      ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
