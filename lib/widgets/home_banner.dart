import 'package:flutter/material.dart';

import '../core/app_scope.dart';
import '../core/format.dart';
import '../core/theme.dart';
import 'fx.dart';

/// Баннер главного экрана: приветствие, дата, короткая сводка и бегущая лента
/// фотографий товаров с витрины (из галереи в Supabase Storage).
class HomeBanner extends StatefulWidget {
  const HomeBanner({super.key, required this.subtitle, this.stats = const []});
  final String subtitle;
  final List<BannerStat> stats;

  @override
  State<HomeBanner> createState() => _HomeBannerState();
}

class BannerStat {
  final IconData icon;
  final String value, label;
  const BannerStat(this.icon, this.value, this.label);
}

class _HomeBannerState extends State<HomeBanner> {
  late final Future<List<String>> _images = context.appRead.repo.showcaseImages();

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final t = Theme.of(context).textTheme;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: [BoxShadow(color: AppColors.tyrian.withValues(alpha: 0.35), blurRadius: 24, offset: const Offset(0, 10))],
      ),
      child: Stack(children: [
        // тёплое свечение в углу
        Positioned(
          right: -60,
          top: -80,
          child: Container(
            width: 240,
            height: 240,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(colors: [AppColors.primary.withValues(alpha: 0.45), AppColors.primary.withValues(alpha: 0)]),
            ),
          ),
        ),
        LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 760;
          final text = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const EqualizerLoader(size: 18, color: AppColors.primary, bars: 4),
              const SizedBox(width: 8),
              Text(Fmt.longDate(DateTime.now()).toUpperCase(),
                  style: t.labelSmall?.copyWith(color: Colors.white70, letterSpacing: 1.4, fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 10),
            Text(greeting(app.profile?.fullName),
                style: t.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(widget.subtitle, style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.78))),
            if (widget.stats.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final s in widget.stats)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(99),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(s.icon, size: 15, color: AppColors.primary),
                      const SizedBox(width: 6),
                      Text(s.value, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                      const SizedBox(width: 4),
                      Text(s.label, style: TextStyle(color: Colors.white.withValues(alpha: 0.75), fontSize: 12)),
                    ]),
                  ),
              ]),
            ],
          ]);
          final strip = FutureBuilder<List<String>>(
            future: _images,
            builder: (context, snap) => SizedBox(
              height: wide ? 150 : 96,
              child: snap.hasData && snap.data!.isNotEmpty
                  ? _Marquee(paths: snap.data!, tile: wide ? 132 : 86)
                  : const SizedBox.shrink(),
            ),
          );
          return Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: wide
                ? Row(children: [
                    Expanded(flex: 5, child: text),
                    const SizedBox(width: AppSpacing.lg),
                    Expanded(flex: 6, child: strip),
                  ])
                : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    text,
                    const SizedBox(height: AppSpacing.lg),
                    strip,
                  ]),
          );
        }),
      ]),
    );
  }
}

/// Бесконечная медленная лента фотографий товаров с затуханием по краям
class _Marquee extends StatefulWidget {
  const _Marquee({required this.paths, required this.tile});
  final List<String> paths;
  final double tile;
  @override
  State<_Marquee> createState() => _MarqueeState();
}

class _MarqueeState extends State<_Marquee> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Duration(seconds: widget.paths.length * 3))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repo = context.appRead.repo;
    final step = widget.tile + 12;
    final total = step * widget.paths.length;
    return ShaderMask(
      shaderCallback: (r) => const LinearGradient(
        colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
        stops: [0, 0.08, 0.92, 1],
      ).createShader(r),
      blendMode: BlendMode.dstIn,
      child: ClipRect(
        child: LayoutBuilder(builder: (context, c) {
          return AnimatedBuilder(
            animation: _c,
            builder: (context, _) {
              final offset = _c.value * total;
              final children = <Widget>[];
              final copies = (c.maxWidth / total).ceil() + 1;
              for (var k = 0; k <= copies; k++) {
                for (var i = 0; i < widget.paths.length; i++) {
                  final x = k * total + i * step - offset;
                  if (x < -step || x > c.maxWidth) continue;
                  final lift = i.isEven ? 0.0 : 10.0;
                  children.add(Positioned(
                    left: x,
                    top: (c.maxHeight - widget.tile) / 2 + (widget.tile < 100 ? 0 : lift - 5),
                    child: Container(
                      width: widget.tile,
                      height: widget.tile,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.18), width: 1.5),
                        boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 12, offset: Offset(0, 6))],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(15),
                        child: Image.network(
                          repo.productImageUrl(widget.paths[i]),
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(color: Colors.white10),
                        ),
                      ),
                    ),
                  ));
                }
              }
              return Stack(children: children);
            },
          );
        }),
      ),
    );
  }
}
