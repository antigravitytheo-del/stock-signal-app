import 'package:flutter/material.dart';

import '../../domain/models/analysis_models.dart';

class AppColors {
  const AppColors._();

  static const Color bg = Color(0xFF0B0F17);
  static const Color surface = Color(0xFF121926);
  static const Color card = Color(0xFF182233);
  static const Color cardElevated = Color(0xFF1E2B40);
  static const Color border = Color(0xFF26344C);

  static const Color textPrimary = Color(0xFFF1F5F9);
  static const Color textSecondary = Color(0xFF94A3B8);
  static const Color textMuted = Color(0xFF64748B);

  static const Color accent = Color(0xFF38BDF8);
  static const Color gold = Color(0xFFF59E0B);
  static const Color purple = Color(0xFFA78BFA);

  static const Color green = Color(0xFF00C896);
  static const Color red = Color(0xFFEF4444);
  static const Color neutral = Color(0xFFF59E0B);
}

class MarketPalette {
  const MarketPalette({required this.greenUp});

  final bool greenUp;

  Color get up => greenUp ? AppColors.green : AppColors.red;
  Color get down => greenUp ? AppColors.red : AppColors.green;

  Color forDelta(double value) {
    if (value > 0) return up;
    if (value < 0) return down;
    return AppColors.textSecondary;
  }

  Color forAction(ActionSignal action) {
    switch (action) {
      case ActionSignal.strongBuy:
      case ActionSignal.buy:
        return up;
      case ActionSignal.hold:
        return AppColors.neutral;
      case ActionSignal.sell:
      case ActionSignal.strongSell:
        return down;
    }
  }

  Color forScore(double score) {
    if (score >= 0.2) return up;
    if (score <= -0.2) return down;
    return AppColors.neutral;
  }
}

class AppTheme {
  const AppTheme._();

  static ThemeData darkTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AppColors.bg,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accent,
        secondary: AppColors.gold,
        surface: AppColors.surface,
        error: AppColors.red,
        onPrimary: Color(0xFF06131E),
        onSurface: AppColors.textPrimary,
      ),
      cardTheme: CardThemeData(
        color: AppColors.card,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.border, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bg,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.accent.withValues(alpha: 0.18),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final active = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active ? AppColors.accent : AppColors.textSecondary,
          );
        }),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.border,
        thickness: 1,
        space: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surface,
        selectedColor: AppColors.accent.withValues(alpha: 0.22),
        side: const BorderSide(color: AppColors.border),
        labelStyle: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}

class Formatters {
  const Formatters._();

  static String price(double value) {
    if (value.abs() >= 1000) return value.toStringAsFixed(1);
    if (value.abs() >= 10) return value.toStringAsFixed(2);
    return value.toStringAsFixed(3);
  }

  static String signedPct(double pct) {
    final sign = pct > 0 ? '+' : '';
    return '$sign${pct.toStringAsFixed(2)}%';
  }

  static String signedScore(double score) {
    final sign = score > 0 ? '+' : '';
    return '$sign${score.toStringAsFixed(1)}';
  }

  static String compactVolume(double v) {
    if (v >= 1e9) return '${(v / 1e9).toStringAsFixed(2)}B';
    if (v >= 1e6) return '${(v / 1e6).toStringAsFixed(2)}M';
    if (v >= 1e3) return '${(v / 1e3).toStringAsFixed(1)}K';
    return v.toStringAsFixed(0);
  }

  static String shortDate(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d';
  }

  static String monthDay(DateTime dt) {
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$m/$d';
  }
}
