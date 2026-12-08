import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Displays the bundled SubaLingua logo with a graceful fallback if assets are rebuilding.
class SubaLinguaLogo extends StatelessWidget {
  final double size;
  final BoxFit fit;

  const SubaLinguaLogo({
    super.key,
    required this.size,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.24),
      child: Image.asset(
        'assets/images/subalingua_logo.png',
        width: size,
        height: size,
        fit: fit,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: AppColors.softLavenderSurface,
              borderRadius: BorderRadius.circular(size * 0.24),
            ),
            alignment: Alignment.center,
            child: Text(
              'SL',
              style: TextStyle(
                color: AppColors.primaryPurple,
                fontSize: (size * 0.36).clamp(10.0, 28.0),
                fontWeight: FontWeight.w800,
              ),
            ),
          );
        },
      ),
    );
  }
}
