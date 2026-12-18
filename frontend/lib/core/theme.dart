/*
 * CipherMind app theme & design system.
 * Obsidian dark surfaces paired with electric violet, cyan, and emerald accents.
 */

import 'package:flutter/material.dart';

class AppTheme {
  // ── Core palette ───────────────────────────────────────────────────────────
  static const Color bg = Color(0xFF05070E);
  static const Color surface = Color(0xFF0B0F1A);
  static const Color card = Color(0xFF111624);
  static const Color cardElevated = Color(0xFF161C2E);
  static const Color border = Color(0xFF1E263D);
  static const Color borderStrong = Color(0xFF2D3859);

  // ── Brand & semantic accents ───────────────────────────────────────────────
  static const Color purple = Color(0xFF8B5CF6);
  static const Color purpleDeep = Color(0xFF6D28D9);
  static const Color primaryCyan = Color(0xFF06B6D4);
  static const Color cyanBright = Color(0xFF22D3EE);
  static const Color successGreen = Color(0xFF10B981);
  static const Color warningYellow = Color(0xFFF59E0B);
  static const Color orangePossible = Color(0xFFFB923C);
  static const Color errorRed = Color(0xFFF87171);

  // ── Typography colors ──────────────────────────────────────────────────────
  static const Color textPrimary = Color(0xFFF1F5F9);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  // ── Backwards-compatible aliases ───────────────────────────────────────────
  static const Color backgroundDark = bg;
  static const Color surfaceDark = surface;
  static const Color cardDark = card;

  // ── Layout breakpoints ─────────────────────────────────────────────────────
  static const double maxHomeWidth = 760.0;
  static const double maxAnalysisWidth = 920.0;

  static const TextStyle monoStyle = TextStyle(
    fontFamily: 'monospace',
    fontFeatures: [FontFeature.tabularFigures()],
  );

  static Color confidenceColor(String confidence) {
    switch (confidence.toLowerCase()) {
      case 'high':
        return successGreen;
      case 'likely':
        return primaryCyan;
      case 'possible':
        return warningYellow;
      default:
        return textMuted;
    }
  }

  static String confidenceLabel(String confidence) {
    switch (confidence.toLowerCase()) {
      case 'high':
        return 'High Confidence';
      case 'likely':
        return 'Likely Match';
      case 'possible':
        return 'Possible';
      default:
        return 'Low Signal';
    }
  }

  static String friendlyCipherName(String cipherType) {
    switch (cipherType.toLowerCase()) {
      case 'caesar':
        return 'Alphabet Shift (Caesar)';
      case 'rot13':
        return 'Flip 13 Letters (ROT-13)';
      case 'rot5':
        return 'Flip 5 Numbers (ROT-5)';
      case 'rot18':
        return 'Letters & Digits (ROT-18)';
      case 'rot47':
        return 'ASCII Rotate (ROT-47)';
      case 'atbash':
        return 'Mirror Alphabet (Atbash)';
      case 'affine':
        return 'Linear Modulo (Affine)';
      case 'vigenere':
        return 'Polyalphabetic (Vigenère)';
      case 'monoalphabetic':
        return 'Monoalphabetic Swap';
      case 'playfair':
        return 'Digraph 5×5 (Playfair)';
      case 'rail_fence':
        return 'Zigzag Rail Fence';
      case 'columnar':
        return 'Columnar Transposition';
      case 'base64':
        return 'Base64 Encoding';
      case 'hex':
        return 'Hexadecimal';
      case 'binary':
        return '8-Bit Binary';
      case 'morse':
        return 'Morse Code';
      case 'url_encoding':
        return 'URL / Escape Encoding';
      default:
        return cipherType.toUpperCase();
    }
  }

  static BoxDecoration glassPanel({
    Color? color,
    Color? borderColor,
    double borderWidth = 1,
    double radius = 16,
    List<BoxShadow>? shadows,
  }) {
    return BoxDecoration(
      color: (color ?? card).withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: borderColor ?? border,
        width: borderWidth,
      ),
      boxShadow: shadows,
    );
  }

  static ThemeData get dark => ThemeData(
        brightness: Brightness.dark,
        colorScheme: const ColorScheme.dark(
          primary: primaryCyan,
          secondary: purple,
          surface: surface,
          error: errorRed,
        ),
        scaffoldBackgroundColor: bg,
        cardColor: card,
        dividerColor: border,
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            color: textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: cardElevated,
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
            borderSide: const BorderSide(color: primaryCyan, width: 1.5),
          ),
          labelStyle: const TextStyle(color: textSecondary),
          hintStyle: TextStyle(color: textMuted.withValues(alpha: 0.7)),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryCyan,
            foregroundColor: bg,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          backgroundColor: cardElevated,
          contentTextStyle: const TextStyle(color: textPrimary, fontSize: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: borderStrong),
          ),
          behavior: SnackBarBehavior.floating,
        ),
        textTheme: const TextTheme(
          headlineLarge: TextStyle(color: textPrimary, fontWeight: FontWeight.w800),
          headlineMedium: TextStyle(color: textPrimary, fontWeight: FontWeight.w700),
          titleMedium: TextStyle(color: textPrimary, fontWeight: FontWeight.w600),
          bodyLarge: TextStyle(color: textPrimary),
          bodyMedium: TextStyle(color: textSecondary),
          labelLarge: TextStyle(color: textPrimary, fontWeight: FontWeight.w600),
        ),
        useMaterial3: true,
      );
}
