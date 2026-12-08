import 'package:flutter/material.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';

class ReviewerRejectedScreen extends StatefulWidget {
  final AppState appState;

  const ReviewerRejectedScreen({super.key, required this.appState});

  @override
  State<ReviewerRejectedScreen> createState() => _ReviewerRejectedScreenState();
}

class _ReviewerRejectedScreenState extends State<ReviewerRejectedScreen> {
  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final entries = state.rejectedEntries;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.darkForest,
        foregroundColor: Colors.white,
        title: const Text(
          'Rejected entries',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.borderLight, width: 1.5),
                ),
                child: entries.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(
                          child: Text(
                            'No rejected entries.',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: entries.length,
                        separatorBuilder: (_, _) =>
                            const Divider(color: AppColors.borderSubtle, height: 1),
                        itemBuilder: (context, index) {
                          final item = entries[index];
                          return Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      item.subanen,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFDE8E8),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: const Text(
                                        'Rejected',
                                        style: TextStyle(
                                          color: AppColors.alertRed,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Submitted by ${item.submittedBy}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                if (item.reviewerNotes != null &&
                                    item.reviewerNotes!.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: AppColors.background,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'Reviewer note: ${item.reviewerNotes}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textBody,
                                      ),
                                    ),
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
