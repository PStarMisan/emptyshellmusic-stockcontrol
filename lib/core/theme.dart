import 'package:flutter/material.dart';

import '../widgets/background.dart';

/// Единая дизайн-система EmptyShellMusic: цвета, отступы, скругления, типографика.
class AppColors {
  AppColors._();
  // Палитра из «Словаря цветовых сочетаний» Сандзо Вады (colors.elwyn.co):
  // №2 Yellow Orange #F99D1B + Dark Tyrian Blue #12354E, №1 Cerulean Blue #0093A5 + English Red #D96629.
  static const primary = Color(0xFFF99D1B); // Yellow Orange — основной акцент
  static const primaryLight = Color(0xFFFFC46E);
  static const primaryDeep = Color(0xFFC46A0A); // для светлой темы (контраст на белом)
  static const secondary = Color(0xFF0093A5); // Cerulean Blue
  static const englishRed = Color(0xFFD96629); // English Red
  static const tyrian = Color(0xFF12354E); // Dark Tyrian Blue
  static const onPrimary = Color(0xFF12354E);

  // Тёмная тема: глубокие оттенки Dark Tyrian Blue вместо графита
  static const graphite900 = Color(0xFF09141D);
  static const graphite800 = Color(0xFF0E1F2C);
  static const graphite700 = Color(0xFF14293A);
  static const graphite600 = Color(0xFF1D3A50);
  static const graphite400 = Color(0xFF6D8496);

  // Светлая тема: тёплая бумага
  static const paper = Color(0xFFFBF7F1);
  static const line = Color(0xFFEADFD0);

  // Семантика
  static const success = Color(0xFF2E9E6B);
  static const warning = Color(0xFFE07A2E);
  static const danger = Color(0xFFE0453A);
  static const info = Color(0xFF0093A5);

  /// Логотип, индикаторы, кольцо аватарки: тёплый градиент
  static const brandGradient = LinearGradient(
    colors: [primary, englishRed],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Шапки с белым текстом: Dark Tyrian Blue → Cerulean Blue
  static const heroGradient = LinearGradient(
    colors: [tyrian, Color(0xFF0B6E80)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static Color fromHex(String? hex, {Color fallback = primary}) {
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
      seedColor: AppColors.secondary,
      brightness: b,
    ).copyWith(
      primary: dark ? AppColors.primary : AppColors.primaryDeep,
      onPrimary: dark ? AppColors.onPrimary : Colors.white,
      primaryContainer: dark ? const Color(0xFF3A2A10) : const Color(0xFFFFE6C2),
      onPrimaryContainer: dark ? AppColors.primaryLight : const Color(0xFF5A3300),
      secondary: AppColors.secondary,
      tertiary: AppColors.englishRed,
      surface: dark ? AppColors.graphite800 : Colors.white,
      surfaceContainerLowest: dark ? AppColors.graphite900 : AppColors.paper,
      surfaceContainerLow: dark ? AppColors.graphite800 : const Color(0xFFFFFCF8),
      surfaceContainer: dark ? AppColors.graphite700 : const Color(0xFFF6EFE6),
      surfaceContainerHigh: dark ? AppColors.graphite600 : const Color(0xFFEFE6DA),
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
