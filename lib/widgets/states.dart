import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/app_scope.dart';
import '../core/app_state.dart';
import '../core/errors.dart';
import '../core/theme.dart';

/// Shimmer-эффект для скелетонов загрузки
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});
  final Widget child;
  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))
    ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? AppColors.graphite700 : const Color(0xFFE9E6F2);
    final hi = dark ? AppColors.graphite600 : const Color(0xFFF7F5FC);
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (rect) {
          final dx = rect.width * (2 * _c.value - 0.5);
          return LinearGradient(
            colors: [base, hi, base],
            stops: const [0.25, 0.5, 0.75],
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            transform: _SlideGradient(dx),
          ).createShader(rect);
        },
        child: child,
      ),
    );
  }
}

class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.dx);
  final double dx;
  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) => Matrix4.translationValues(dx - bounds.width / 2, 0, 0);
}

class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height = 14, this.radius = 6});
  final double? width;
  final double height, radius;
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(radius)),
      );
}

/// Скелетон списка: карточки-заглушки с shimmer
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 8, this.withImage = true});
  final int count;
  final bool withImage;
  @override
  Widget build(BuildContext context) {
    return Shimmer(
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: count,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.md),
        itemBuilder: (_, i) => Row(children: [
          if (withImage) const SkeletonBox(width: 52, height: 52, radius: 12),
          if (withImage) const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SkeletonBox(width: 120.0 + (i * 37) % 140, height: 14),
              const SizedBox(height: 8),
              SkeletonBox(width: 80.0 + (i * 53) % 90, height: 11),
            ]),
          ),
          const SkeletonBox(width: 48, height: 20),
        ]),
      ),
    );
  }
}

class SkeletonGrid extends StatelessWidget {
  const SkeletonGrid({super.key});
  @override
  Widget build(BuildContext context) => Shimmer(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(children: [
            Row(children: List.generate(
                2,
                (_) => const Expanded(
                    child: Padding(padding: EdgeInsets.all(6), child: SkeletonBox(height: 96, radius: 16))))),
            Row(children: List.generate(
                2,
                (_) => const Expanded(
                    child: Padding(padding: EdgeInsets.all(6), child: SkeletonBox(height: 96, radius: 16))))),
            const Padding(padding: EdgeInsets.all(6), child: SkeletonBox(height: 220, radius: 16)),
          ]),
        ),
      );
}

/// Иллюстрации в музыкальном стиле для пустых состояний и ошибок
enum Illustration { vinyl, notes, cable, search, box }

class MusicIllustration extends StatefulWidget {
  const MusicIllustration({super.key, this.kind = Illustration.vinyl, this.size = 140});
  final Illustration kind;
  final double size;
  @override
  State<MusicIllustration> createState() => _MusicIllustrationState();
}

class _MusicIllustrationState extends State<MusicIllustration> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => CustomPaint(
          painter: _IllustrationPainter(widget.kind, _c.value, scheme.primary, scheme.secondary,
              Theme.of(context).brightness == Brightness.dark),
        ),
      ),
    );
  }
}

class _IllustrationPainter extends CustomPainter {
  _IllustrationPainter(this.kind, this.t, this.primary, this.secondary, this.dark);
  final Illustration kind;
  final double t;
  final Color primary, secondary;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final glow = Paint()
      ..shader = RadialGradient(colors: [primary.withValues(alpha: 0.28), primary.withValues(alpha: 0)])
          .createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, glow);

    switch (kind) {
      case Illustration.vinyl:
      case Illustration.search:
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(t * 2 * math.pi);
        final disc = Paint()..color = dark ? const Color(0xFF0B0B10) : const Color(0xFF26222F);
        canvas.drawCircle(Offset.zero, r * 0.62, disc);
        final groove = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white.withValues(alpha: 0.10);
        for (var k = 0; k < 6; k++) {
          canvas.drawCircle(Offset.zero, r * (0.30 + k * 0.05), groove);
        }
        final label = Paint()..shader = AppColors.brandGradient.createShader(Rect.fromCircle(center: Offset.zero, radius: r * 0.22));
        canvas.drawCircle(Offset.zero, r * 0.22, label);
        canvas.drawCircle(Offset.zero, r * 0.035, Paint()..color = Colors.white);
        canvas.drawArc(Rect.fromCircle(center: Offset.zero, radius: r * 0.5), -0.6, 0.8, false,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = Colors.white.withValues(alpha: 0.18));
        canvas.restore();
        if (kind == Illustration.search) {
          final lens = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.07
            ..color = secondary;
          final lc = c + Offset(r * 0.38, r * 0.38);
          canvas.drawCircle(lc, r * 0.2, lens);
          canvas.drawLine(lc + Offset(r * 0.14, r * 0.14), lc + Offset(r * 0.32, r * 0.32), lens..strokeCap = StrokeCap.round);
        }
      case Illustration.notes:
      case Illustration.box:
        if (kind == Illustration.box) {
          final box = RRect.fromRectAndRadius(Rect.fromCenter(center: c + Offset(0, r * 0.15), width: r * 1.1, height: r * 0.8),
              Radius.circular(r * 0.1));
          canvas.drawRRect(box, Paint()..shader = AppColors.brandGradient.createShader(box.outerRect));
          canvas.drawLine(c + Offset(-r * 0.55, -r * 0.05), c + Offset(r * 0.55, -r * 0.05),
              Paint()
                ..color = Colors.white.withValues(alpha: 0.35)
                ..strokeWidth = 2);
        }
        for (var k = 0; k < 3; k++) {
          final phase = (t + k / 3) % 1.0;
          final x = c.dx + (k - 1) * r * 0.45;
          final y = c.dy - r * 0.1 - math.sin(phase * 2 * math.pi) * r * 0.12 - (kind == Illustration.box ? r * 0.45 : 0);
          _note(canvas, Offset(x, y), r * 0.18, k.isEven ? primary : secondary);
        }
      case Illustration.cable:
        final p = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.08
          ..strokeCap = StrokeCap.round
          ..color = secondary;
        final gap = r * 0.12 + math.sin(t * 2 * math.pi) * r * 0.04;
        final left = Path()
          ..moveTo(c.dx - r * 0.9, c.dy + r * 0.3)
          ..quadraticBezierTo(c.dx - r * 0.5, c.dy - r * 0.4, c.dx - gap - r * 0.15, c.dy);
        final right = Path()
          ..moveTo(c.dx + r * 0.9, c.dy - r * 0.3)
          ..quadraticBezierTo(c.dx + r * 0.5, c.dy + r * 0.4, c.dx + gap + r * 0.15, c.dy);
        canvas.drawPath(left, p);
        canvas.drawPath(right, p..color = primary);
        final plug = Paint()..color = secondary;
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx - gap - r * 0.1, c.dy), width: r * 0.22, height: r * 0.16), const Radius.circular(3)), plug);
        canvas.drawLine(Offset(c.dx - gap, c.dy), Offset(c.dx - gap + r * 0.06, c.dy),
            Paint()
              ..strokeWidth = r * 0.05
              ..color = Colors.grey);
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(c.dx + gap + r * 0.1, c.dy), width: r * 0.22, height: r * 0.16), const Radius.circular(3)), Paint()..color = primary);
    }
  }

  void _note(Canvas canvas, Offset o, double s, Color color) {
    final p = Paint()..color = color;
    canvas.save();
    canvas.translate(o.dx, o.dy);
    canvas.rotate(-0.35);
    canvas.drawOval(Rect.fromCenter(center: Offset(0, s * 0.9), width: s * 0.95, height: s * 0.7), p);
    canvas.restore();
    canvas.drawRect(Rect.fromLTWH(o.dx + s * 0.38, o.dy - s * 1.1, s * 0.12, s * 2.0), p);
    final flag = Path()
      ..moveTo(o.dx + s * 0.5, o.dy - s * 1.1)
      ..quadraticBezierTo(o.dx + s * 1.1, o.dy - s * 0.6, o.dx + s * 0.8, o.dy - s * 0.1)
      ..quadraticBezierTo(o.dx + s * 0.9, o.dy - s * 0.6, o.dx + s * 0.5, o.dy - s * 0.7)
      ..close();
    canvas.drawPath(flag, p);
  }

  @override
  bool shouldRepaint(covariant _IllustrationPainter old) => old.t != t || old.primary != primary;
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.message,
    this.illustration = Illustration.notes,
    this.action,
  });
  final String title;
  final String? message;
  final Illustration illustration;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            MusicIllustration(kind: illustration),
            const SizedBox(height: AppSpacing.lg),
            Text(title, style: t.titleMedium, textAlign: TextAlign.center),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(message!,
                  style: t.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                  textAlign: TextAlign.center),
            ],
            if (action != null) ...[const SizedBox(height: AppSpacing.lg), action!],
          ]),
        ),
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({super.key, required this.error, this.onRetry});
  final AppError error;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    return EmptyState(
      illustration: error.isNetwork ? Illustration.cable : Illustration.vinyl,
      title: error.isNetwork ? 'Нет подключения к сети' : 'Не удалось загрузить данные',
      message: error.isNetwork ? 'Кабель выдернут 🎸 Проверьте интернет — данные обновятся автоматически.' : error.message,
      action: onRetry == null
          ? null
          : FilledButton.tonalIcon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Повторить')),
    );
  }
}

/// Универсальный загрузчик: shimmer → данные / пусто / ошибка / нет сети.
/// Перезагружается при изменениях указанных таблиц (Realtime) без мерцания.
class Loader<T> extends StatefulWidget {
  const Loader({
    super.key,
    required this.load,
    required this.builder,
    this.isEmpty,
    this.empty,
    this.skeleton,
    this.reloadOn = const {},
    this.deps = const [],
  });

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, Future<void> Function() reload) builder;
  final bool Function(T data)? isEmpty;
  final Widget? empty;
  final Widget? skeleton;
  final Set<String> reloadOn;
  final List<Object?> deps;

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  T? _data;
  bool _has = false;
  AppError? _error;
  int _gen = 0;
  Timer? _debounce;
  VoidCallback? _rtListener;
  RealtimeHub? _hub;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_rtListener == null && widget.reloadOn.isNotEmpty) {
      final hub = AppScope.of(context, listen: false).realtime;
      _hub = hub;
      _rtListener = () {
        final ev = hub.value;
        if (ev.table == '*' || widget.reloadOn.contains(ev.table)) {
          _debounce?.cancel();
          _debounce = Timer(const Duration(milliseconds: 350), () {
            if (mounted) _reload(silent: true);
          });
        }
      };
      hub.addListener(_rtListener!);
    }
  }

  @override
  void didUpdateWidget(covariant Loader<T> old) {
    super.didUpdateWidget(old);
    if (!_listEquals(old.deps, widget.deps)) _reload();
  }

  bool _listEquals(List<Object?> a, List<Object?> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _reload({bool silent = false}) async {
    final gen = ++_gen;
    if (!silent) {
      setState(() {
        if (!_has) _error = null;
      });
    }
    final app = AppScope.of(context, listen: false);
    try {
      final d = await widget.load();
      if (!mounted || gen != _gen) return;
      app.reportOk();
      setState(() {
        _data = d;
        _has = true;
        _error = null;
      });
    } catch (e) {
      if (!mounted || gen != _gen) return;
      final err = AppError.from(e);
      app.reportError(err);
      setState(() {
        _error = err;
      });
      if (_has && !silent && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err.message)));
      }
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    if (_rtListener != null) _hub?.removeListener(_rtListener!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (_has) {
      final d = _data as T;
      if (widget.isEmpty?.call(d) ?? false) {
        child = RefreshIndicator(
          onRefresh: _reload,
          child: LayoutBuilder(
            builder: (_, c) => SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: SizedBox(height: c.maxHeight, child: widget.empty ?? const EmptyState(title: 'Здесь пока пусто')),
            ),
          ),
        );
      } else {
        child = RefreshIndicator(onRefresh: _reload, child: widget.builder(context, d, _reload));
      }
    } else if (_error != null) {
      child = ErrorState(error: _error!, onRetry: _reload);
    } else {
      child = widget.skeleton ?? const SkeletonList();
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: KeyedSubtree(key: ValueKey(_has ? 'data' : (_error != null ? 'error' : 'loading')), child: child),
    );
  }
}
