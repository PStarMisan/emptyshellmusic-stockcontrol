import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Градиентный фон приложения: графит + фиолетовое/синее свечение, медленно плавающие «пятна света»
/// и едва заметные ноты. Рисуется под каждой страницей (см. [BackgroundPageTransitionsBuilder]).
class AppBackground extends StatefulWidget {
  const AppBackground({super.key, required this.child, this.animate = true});
  final Widget child;
  final bool animate;

  @override
  State<AppBackground> createState() => _AppBackgroundState();
}

class _AppBackgroundState extends State<AppBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Stack(fit: StackFit.expand, children: [
      DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: dark
                ? const [Color(0xFF0F2434), Color(0xFF09141D), Color(0xFF07202A)]
                : const [Color(0xFFFFF3E2), Color(0xFFFBF7F1), Color(0xFFE6F4F5)],
          ),
        ),
      ),
      RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(painter: _GlowPainter(_c.value, dark)),
        ),
      ),
      widget.child,
    ]);
  }
}

class _GlowPainter extends CustomPainter {
  _GlowPainter(this.t, this.dark);
  final double t;
  final bool dark;

  void _blob(Canvas canvas, Offset c, double r, Color color) {
    final paint = Paint()
      ..shader = RadialGradient(colors: [color, color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, paint);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final a = t * 2 * math.pi;
    final w = size.width, h = size.height;
    final k = dark ? 1.0 : 0.55;
    _blob(canvas, Offset(w * (0.85 + 0.05 * math.sin(a)), h * (0.08 + 0.05 * math.cos(a))), math.max(w, h) * 0.45,
        AppColors.primary.withValues(alpha: 0.13 * k));
    _blob(canvas, Offset(w * (0.08 + 0.06 * math.cos(a)), h * (0.92 + 0.04 * math.sin(a))), math.max(w, h) * 0.42,
        AppColors.secondary.withValues(alpha: 0.22 * k));
    _blob(canvas, Offset(w * (0.5 + 0.2 * math.sin(a + 1.3)), h * (0.55 + 0.12 * math.cos(a + 0.7))), math.max(w, h) * 0.25,
        AppColors.englishRed.withValues(alpha: 0.05 * k));
    // Едва заметные ноты, медленно поднимающиеся вверх
    final notePaint = Paint()..color = (dark ? Colors.white : AppColors.primary).withValues(alpha: dark ? 0.035 : 0.05);
    for (var i = 0; i < 7; i++) {
      final x = w * ((i * 0.153 + 0.07) % 1);
      final y = h - ((t * h * 0.6 + i * h * 0.37) % (h * 1.1));
      final s = 10.0 + (i % 3) * 5;
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(-0.35);
      canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: s * 1.2, height: s * 0.85), notePaint);
      canvas.restore();
      canvas.drawRect(Rect.fromLTWH(x + s * 0.5, y - s * 2.2, s * 0.14, s * 2.2), notePaint);
    }
  }

  @override
  bool shouldRepaint(_GlowPainter old) => old.t != t || old.dark != dark;
}

/// Переходы между страницами, при которых каждая страница рисует свой градиентный фон
/// (Scaffold в теме прозрачный), поэтому фон есть везде, а страницы не просвечивают друг через друга.
class BackgroundPageTransitionsBuilder extends PageTransitionsBuilder {
  const BackgroundPageTransitionsBuilder(this.inner);
  final PageTransitionsBuilder inner;

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    return inner.buildTransitions(route, context, animation, secondaryAnimation, AppBackground(child: child));
  }
}

/// «Стеклянная» панель с размытием фона
class GlassPanel extends StatelessWidget {
  const GlassPanel({super.key, required this.child, this.padding = const EdgeInsets.all(AppSpacing.xl), this.radius = AppRadius.xl});
  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: (dark ? AppColors.graphite800 : Colors.white).withValues(alpha: dark ? 0.72 : 0.82),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.08 : 0.6)),
          ),
          child: child,
        ),
      ),
    );
  }
}
