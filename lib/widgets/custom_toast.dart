import 'dart:ui';

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class FloatingToastWidget extends StatelessWidget {
  final List<String> messages;
  final void Function(int index)? onDismissIndex;
  final double bottomOffset;

  const FloatingToastWidget({
    super.key,
    required this.messages,
    this.onDismissIndex,
    this.bottomOffset = 128,
  });

  @override
  Widget build(BuildContext context) {
    if (messages.isEmpty) return const SizedBox.shrink();

    return Positioned(
      left: 16,
      right: 16,
      bottom: bottomOffset,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        verticalDirection: VerticalDirection.up,
        children: [
          for (int i = 0; i < messages.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Material(
                color: Colors.transparent,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.glassFill(context, opacity: 0.92),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: i == 0
                              ? AppColors.neonCyan.withValues(alpha: 0.6)
                              : AppTheme.glassBorder(context),
                          width: 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: 16,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == 0
                                  ? AppColors.neonCyan
                                  : AppColors.primaryPurple,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              messages[i],
                              style: TextStyle(
                                color: AppTheme.textPrimary(context),
                                fontSize: 13.5,
                                height: 1.35,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (onDismissIndex != null)
                            GestureDetector(
                              onTap: () => onDismissIndex!(i),
                              child: Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Icon(
                                  Icons.close_rounded,
                                  color: AppTheme.textMuted(context),
                                  size: 18,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
