import 'package:flutter/material.dart';

class PhishGuardTheme {
  static const Color navy = Color(0xFF0F172A);
  static const Color slate = Color(0xFF334155);
  static const Color mutedText = Color(0xFF64748B);
  static const Color canvas = Color(0xFFF4F6FA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2E8F0);
  static const Color accentBlue = Color(0xFF1D4ED8);
  static const Color accentBlueBg = Color(0xFFEFF6FF);

  static const Color scam = Color(0xFFDC2626);
  static const Color scamBg = Color(0xFFFEF2F2);
  static const Color scamBorder = Color(0xFFFECACA);

  static const Color review = Color(0xFFD97706);
  static const Color reviewBg = Color(0xFFFFFBEB);
  static const Color reviewBorder = Color(0xFFFDE68A);

  static const Color safe = Color(0xFF059669);
  static const Color safeBg = Color(0xFFECFDF5);
  static const Color safeBorder = Color(0xFFA7F3D0);

  static ThemeData buildLightTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: accentBlue,
      brightness: Brightness.light,
      surface: surface,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: canvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: surface,
        foregroundColor: navy,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: accentBlue, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accentBlue,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: slate,
          side: const BorderSide(color: border),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  static BoxDecoration panelDecoration({
    Color color = surface,
    Color borderColor = border,
    double radius = 16,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor),
    );
  }

  static Color verdictColor(String verdict) {
    switch (verdict.toUpperCase()) {
      case 'SCAM':
        return scam;
      case 'NEEDS_REVIEW':
      case 'UNCLEAR':
        return review;
      case 'LIKELY_SAFE':
      case 'SAFE':
        return safe;
      default:
        return slate;
    }
  }

  static Color verdictBg(String verdict) {
    switch (verdict.toUpperCase()) {
      case 'SCAM':
        return scamBg;
      case 'NEEDS_REVIEW':
      case 'UNCLEAR':
        return reviewBg;
      case 'LIKELY_SAFE':
      case 'SAFE':
        return safeBg;
      default:
        return const Color(0xFFF1F5F9);
    }
  }

  static Color verdictBorder(String verdict) {
    switch (verdict.toUpperCase()) {
      case 'SCAM':
        return scamBorder;
      case 'NEEDS_REVIEW':
      case 'UNCLEAR':
        return reviewBorder;
      case 'LIKELY_SAFE':
      case 'SAFE':
        return safeBorder;
      default:
        return border;
    }
  }

  static String verdictLabel(String verdict) {
    switch (verdict.toUpperCase()) {
      case 'SCAM':
        return 'Likely Scam';
      case 'NEEDS_REVIEW':
      case 'UNCLEAR':
        return 'Needs Human Review';
      case 'LIKELY_SAFE':
      case 'SAFE':
        return 'Likely Safe';
      default:
        return verdict;
    }
  }

  static IconData verdictIcon(String verdict) {
    switch (verdict.toUpperCase()) {
      case 'SCAM':
        return Icons.gpp_bad_rounded;
      case 'NEEDS_REVIEW':
      case 'UNCLEAR':
        return Icons.policy_rounded;
      case 'LIKELY_SAFE':
      case 'SAFE':
        return Icons.verified_user_rounded;
      default:
        return Icons.shield_outlined;
    }
  }
}
