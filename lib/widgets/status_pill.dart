import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class VerifiedPill extends StatelessWidget {
  final bool compact;
  const VerifiedPill({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: AppColors.lightForest,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.check,
            size: 14,
            color: AppColors.verifiedGreen,
          ),
          const SizedBox(width: 4),
          Text(
            'Verified',
            style: TextStyle(
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w700,
              color: AppColors.verifiedGreen,
            ),
          ),
        ],
      ),
    );
  }
}

class AiSuggestionPill extends StatelessWidget {
  final bool compact;
  const AiSuggestionPill({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: AppColors.warningBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.auto_awesome,
            size: 13,
            color: AppColors.warningText,
          ),
          const SizedBox(width: 4),
          Text(
            'AI suggestion',
            style: TextStyle(
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w700,
              color: AppColors.warningText,
            ),
          ),
        ],
      ),
    );
  }
}

class PendingPill extends StatelessWidget {
  final bool compact;
  const PendingPill({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: AppColors.warningBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Pending',
        style: TextStyle(
          fontSize: compact ? 11 : 12,
          fontWeight: FontWeight.w700,
          color: AppColors.warningText,
        ),
      ),
    );
  }
}

class TypeBadge extends StatelessWidget {
  final String label;
  final bool isAi;

  const TypeBadge({super.key, required this.label, this.isAi = false});

  @override
  Widget build(BuildContext context) {
    final bg = isAi ? AppColors.warningBg : const Color(0xFFE8EEF5);
    final text = isAi ? AppColors.warningText : const Color(0xFF2B4D6F);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: text,
        ),
      ),
    );
  }
}

