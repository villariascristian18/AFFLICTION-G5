import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/audio_player_widget.dart';

class AdminRecordingsScreen extends StatelessWidget {
  final AppState appState;

  const AdminRecordingsScreen({super.key, required this.appState});

  final List<Map<String, dynamic>> _recordings = const [
    {'subanen': 'Gompia gendaw', 'speaker': 'Timuay Datu Vicente', 'consent': 'Signed & Verified', 'date': '2 weeks ago', 'duration': 2},
    {'subanen': 'Madagong', 'speaker': 'Bae Lilibeth', 'consent': 'Signed & Verified', 'date': '9 days ago', 'duration': 3},
    {'subanen': 'Buklog', 'speaker': 'Council of Elders', 'consent': 'Signed & Verified', 'date': '1 month ago', 'duration': 2},
    {'subanen': 'Balay', 'speaker': 'Elder Bae Maria', 'consent': 'Signed & Verified', 'date': '12 days ago', 'duration': 2},
    {'subanen': 'Sample word', 'speaker': 'Contributor A', 'consent': 'Digital Consent Recorded', 'date': '2 days ago', 'duration': 2},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.darkForest,
        foregroundColor: Colors.white,
        title: const Text('Recordings & consent', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SafeArea(
        child: ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: _recordings.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final rec = _recordings[index];
            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.borderLight, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        rec['subanen'] as String,
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.lightForest,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.verified, size: 12, color: AppColors.verifiedGreen),
                            const SizedBox(width: 4),
                            Text(
                              rec['consent'] as String,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.verifiedGreen,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Recorded by ${rec['speaker']} • ${rec['date']}',
                    style: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 12),
                  AudioPronunciationPlayer(durationSeconds: rec['duration'] as int),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
