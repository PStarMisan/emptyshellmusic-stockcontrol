import 'package:flutter/material.dart';

import '../widgets/background.dart';

/// Единая дизайн-система EmptyShellMusic: цвета, отступы, скругления, типографика.
class AppColors {
  AppColors._();
  static const violet = Color(0xFF7C3AED);
  static const indigo = Color(0xFF6366F1);
  static const violetLight = Color(0xFFA78BFA);

  // Тёмный графит
  static const graphite900 = Color(0xFF0F1015);
  static const graphite800 = Color(0xFF16181F);
  static const graphite700 = Color(0xFF1E2129);
  static const graphite600 = Color(0xFF2A2E39);
  static const graphite400 = Color(0xFF6B7080);

  // Светлая тема
  static const paper = Color(0xFFF6F5FB);
  static const line = Color(0xFFE6E3F0);

  // Семантика
  static const success = Color(0xFF10B981);
  static const warning = Color(0xFFF59E0B);
  static const danger = Color(0xFFEF4444);
  static const info = Color(0xFF06B6D4);

  static const brandGradient = LinearGradient(
    colors: [violet, indigo],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static Color fromHex(String? hex, {Color fallback = violet}) {
    if (hex == null || hex.length < 7) return fallback;
    final v = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
    return v == null ? fallback : Color(0xFF000000 | v);
  }
}

class AppSpacing {
  AppSpacing._();
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

class AppRadius {
  AppRadius._();
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static final card = BorderRadius.circular(lg);
  static final input = BorderRadius.circular(md);
}

class AppBreakpoints {
  AppBreakpoints._();
  static const tablet = 720.0;
  static const desktop = 1100.0;
}

class AppTheme {
  AppTheme._();

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness b) {
    final dark = b == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.violet,
      brightness: b,
    ).copyWith(
      primary: dark ? AppColors.violetLight : AppColors.violet,
      secondary: AppColors.indigo,
      surface: dark ? AppColors.graphite800 : Colors.white,
      surfaceContainerLowest: dark ? AppColors.graphite900 : AppColors.paper,
      surfaceContainerLow: dark ? AppColors.graphite800 : const Color(0xFFFBFAFE),
      surfaceContainer: dark ? AppColors.graphite700 : const Color(0xFFF1EFF8),
      surfaceContainerHigh: dark ? AppColors.graphite600 : const Color(0xFFEAE7F4),
      outlineVariant: dark ? AppColors.graphite600 : AppColors.line,
      error: AppColors.danger,
    );
    final base = ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      fontFamily: 'Inter',
      // Фон рисует AppBackground (градиент) — сами экраны прозрачные
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: dark ? AppColors.graphite800 : Colors.white,
    );
    final text = base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.5),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
      titleLarge: base.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: base.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      labelLarge: base.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    );
    return base.copyWith(
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        // полупрозрачные «стеклянные» карточки поверх градиента
        color: dark ? AppColors.graphite800.withValues(alpha: 0.78) : Colors.white.withValues(alpha: 0.86),
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.card,
          side: BorderSide(color: dark ? Colors.white.withValues(alpha: 0.07) : AppColors.line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: dark ? AppColors.graphite700.withValues(alpha: 0.85) : Colors.white.withValues(alpha: 0.92),
        border: OutlineInputBorder(borderRadius: AppRadius.input, borderSide: BorderSide(color: scheme.outlineVariant)),
        enabledBorder: OutlineInputBorder(borderRadius: AppRadius.input, borderSide: BorderSide(color: scheme.outlineVariant)),
        focusedBorder: OutlineInputBorder(borderRadius: AppRadius.input, borderSide: BorderSide(color: scheme.primary, width: 2)),
        contentPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.input),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontFamily: 'Inter'),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(borderRadius: AppRadius.input),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: dark ? AppColors.graphite800.withValues(alpha: 0.9) : Colors.white.withValues(alpha: 0.92),
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
        surfaceTintColor: Colors.transparent,
        labelTextStyle: WidgetStatePropertyAll(text.labelSmall?.copyWith(fontWeight: FontWeight.w600)),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: dark ? AppColors.graphite900.withValues(alpha: 0.55) : Colors.white.withValues(alpha: 0.6),
        indicatorColor: scheme.primary.withValues(alpha: 0.16),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
      // Каждая страница рисует градиентный фон внутри перехода (см. BackgroundPageTransitionsBuilder)
      pageTransitionsTheme: PageTransitionsTheme(builders: {
        for (final p in TargetPlatform.values)
          p: p == TargetPlatform.android
              ? const BackgroundPageTransitionsBuilder(FadeForwardsPageTransitionsBuilder())
              : const BackgroundPageTransitionsBuilder(FadeUpwardsPageTransitionsBuilder()),
      }),
    );
  }
}
