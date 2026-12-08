import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../widgets/smooth_transitions.dart';

class AppColors {
  // Light Glassmorphism palette (default) with SubaLingua logo accents
  static const Color background = Color(0xFFEEF3FF);
  static const Color skyTop = Color(0xFFF3F6FF);
  static const Color skyMid = Color(0xFFE3EBFF);
  static const Color skyBottom = Color(0xFFEAE5FF);
  static const Color skyGlow = Color(0xFFD5E1FF);
  static const Color pastelMintGlow = Color(0xFF19D3FF);
  static const Color pastelLavenderGlow = Color(0xFF6F5BFF);

  // Dark Midnight-Navy Glassmorphism palette
  static const Color darkBackground = Color(0xFF0B1020);
  static const Color darkSkyTop = Color(0xFF0B1020);
  static const Color darkSkyMid = Color(0xFF121A34);
  static const Color darkSkyBottom = Color(0xFF1B1438);
  static const Color darkCardSurface = Color(0xFF161E38);
  static const Color darkTextPrimary = Color(0xFFF4F7FF);
  static const Color darkTextBody = Color(0xFFCBD4F0);
  static const Color darkTextMuted = Color(0xFF909CC2);

  static const Color neonCyan = Color(0xFF19D3FF);
  static const Color neonOrange = Color(0xFFFF6B3D);
  static const Color primaryPurple = Color(0xFF5D6BFF);
  static const Color primaryPurpleDark = Color(0xFF4753E0);

  // Card & accent surfaces
  static const Color pastelMintCard = Color(0xFF19D3FF);
  static const Color pastelLavenderCard = Color(0xFFD5DCFF);
  static const Color pastelAmberCard = Color(0xFFFFB86B);
  static const Color pastelPinkCard = Color(0xFFFF88AA);
  static const Color softLavenderSurface = Color(0xFFEBF0FF);
  static const Color softMintSurface = Color(0xFFE6F9F5);
  static const Color darkInk = Color(0xFF141933);

  // Semantic tokens (Light default)
  static const Color darkForest = Color(0xFF161E38);
  static const Color primaryGreen = Color(0xFF5D6BFF);
  static const Color lightForest = Color(0xFFEBF0FF);
  static const Color darkSageText = Color(0xFF283566);
  static const Color verifiedGreen = Color(0xFF16A36E);

  static const Color terracotta = Color(0xFFFF6B3D);
  static const Color deepTerracotta = Color(0xFFE05228);
  static const Color darkTerracotta = Color(0xFFB83D18);
  static const Color lightTerracottaBg = Color(0xFFFFEFEA);
  static const Color alertRed = Color(0xFFE5394D);

  static const Color goldenAmber = Color(0xFFFFB84D);
  static const Color warningBg = Color(0xFFFFF5D9);
  static const Color warningText = Color(0xFF7A5200);
  static const Color warningDeepText = Color(0xFF5E3F00);

  // Neutral & Border colors (Light default)
  static const Color borderLight = Color(0xFFDDE4FA);
  static const Color borderMedium = Color(0xFFC8D2F2);
  static const Color borderSubtle = Color(0xFFEDF1FC);
  static const Color textPrimary = Color(0xFF141933);
  static const Color textMuted = Color(0xFF6B769B);
  static const Color textBody = Color(0xFF343E63);
  static const Color textLightHeader = Color(0xFFE9EEFF);
  static const Color cardWhite = Color(0xFFFFFFFF);
}

class AppTheme {
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static BoxDecoration pageBackground(BuildContext context) {
    final dark = isDark(context);
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: dark
            ? const [
                AppColors.darkSkyTop,
                AppColors.darkSkyMid,
                AppColors.darkSkyBottom,
              ]
            : const [
                AppColors.skyTop,
                AppColors.skyMid,
                AppColors.skyBottom,
              ],
        stops: const [0.0, 0.52, 1.0],
      ),
    );
  }

  static Color glassFill(BuildContext context, {double opacity = 0.78}) {
    return (isDark(context) ? AppColors.darkCardSurface : Colors.white)
        .withValues(alpha: opacity);
  }

  static Color glassBorder(BuildContext context) {
    return isDark(context)
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.white.withValues(alpha: 0.85);
  }

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? AppColors.darkTextPrimary : AppColors.textPrimary;

  static Color textBody(BuildContext context) =>
      isDark(context) ? AppColors.darkTextBody : AppColors.textBody;

  static Color textMuted(BuildContext context) =>
      isDark(context) ? AppColors.darkTextMuted : AppColors.textMuted;

  static Color softSurface(BuildContext context) => isDark(context)
      ? const Color(0xFF1E2747)
      : AppColors.softLavenderSurface;

  static BoxDecoration get pastelPageBackground => const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.skyTop,
            AppColors.skyMid,
            AppColors.skyBottom,
          ],
          stops: [0.0, 0.52, 1.0],
        ),
      );

  static BoxDecoration get frostedCardDecoration => BoxDecoration(
        color: Colors.white.withValues(alpha: 0.82),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.85),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2D3E9E).withValues(alpha: 0.10),
            blurRadius: 22,
            offset: const Offset(0, 8),
          ),
        ],
      );

  static const PageTransitionsTheme _pageTransitions = PageTransitionsTheme(
    builders: {
      TargetPlatform.android: SmoothPageTransitionsBuilder(),
      TargetPlatform.iOS: SmoothPageTransitionsBuilder(),
      TargetPlatform.windows: SmoothPageTransitionsBuilder(),
      TargetPlatform.macOS: SmoothPageTransitionsBuilder(),
      TargetPlatform.linux: SmoothPageTransitionsBuilder(),
    },
  );

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AppColors.background,
      pageTransitionsTheme: _pageTransitions,
      colorScheme: const ColorScheme(
        brightness: Brightness.light,
        primary: AppColors.primaryPurple,
        onPrimary: Colors.white,
        secondary: AppColors.neonCyan,
        onSecondary: AppColors.darkInk,
        error: AppColors.alertRed,
        onError: Colors.white,
        surface: AppColors.cardWhite,
        onSurface: AppColors.textPrimary,
      ),
      fontFamily: GoogleFonts.plusJakartaSans().fontFamily,
      textTheme: TextTheme(
        displayLarge: GoogleFonts.plusJakartaSans(
          fontSize: 34,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
          height: 1.15,
        ),
        displayMedium: GoogleFonts.plusJakartaSans(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
          height: 1.18,
        ),
        titleLarge: GoogleFonts.plusJakartaSans(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
        titleMedium: GoogleFonts.plusJakartaSans(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
        bodyLarge: GoogleFonts.plusJakartaSans(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: AppColors.textBody,
          height: 1.45,
        ),
        bodyMedium: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: AppColors.textMuted,
          height: 1.4,
        ),
        labelLarge: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
        labelSmall: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: AppColors.textMuted,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.85),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: AppColors.borderLight, width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: AppColors.borderLight, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: AppColors.primaryPurple, width: 1.6),
        ),
        hintStyle: GoogleFonts.plusJakartaSans(
          color: AppColors.textMuted,
          fontSize: 14,
        ),
      ),
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.darkBackground,
      pageTransitionsTheme: _pageTransitions,
      colorScheme: const ColorScheme(
        brightness: Brightness.dark,
        primary: AppColors.primaryPurple,
        onPrimary: Colors.white,
        secondary: AppColors.neonCyan,
        onSecondary: Color(0xFF07101F),
        error: AppColors.alertRed,
        onError: Colors.white,
        surface: AppColors.darkCardSurface,
        onSurface: AppColors.darkTextPrimary,
      ),
      fontFamily: GoogleFonts.plusJakartaSans().fontFamily,
      textTheme: TextTheme(
        displayLarge: GoogleFonts.plusJakartaSans(
          fontSize: 34,
          fontWeight: FontWeight.w700,
          color: AppColors.darkTextPrimary,
          height: 1.15,
        ),
        displayMedium: GoogleFonts.plusJakartaSans(
          fontSize: 28,
          fontWeight: FontWeight.w700,
          color: AppColors.darkTextPrimary,
          height: 1.18,
        ),
        titleLarge: GoogleFonts.plusJakartaSans(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: AppColors.darkTextPrimary,
        ),
        titleMedium: GoogleFonts.plusJakartaSans(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: AppColors.darkTextPrimary,
        ),
        bodyLarge: GoogleFonts.plusJakartaSans(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: AppColors.darkTextBody,
          height: 1.45,
        ),
        bodyMedium: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: AppColors.darkTextMuted,
          height: 1.4,
        ),
        labelLarge: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
        labelSmall: GoogleFonts.plusJakartaSans(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: AppColors.darkTextMuted,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF1E2747).withValues(alpha: 0.78),
        contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16), width: 1.2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.16), width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: const BorderSide(color: AppColors.neonCyan, width: 1.6),
        ),
        hintStyle: GoogleFonts.plusJakartaSans(
          color: AppColors.darkTextMuted,
          fontSize: 14,
        ),
      ),
    );
  }
}
