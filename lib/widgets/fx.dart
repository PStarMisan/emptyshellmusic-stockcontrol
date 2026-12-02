import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Индикатор загрузки «эквалайзер»: прыгающие полоски
class EqualizerLoader extends StatefulWidget {
  const EqualizerLoader({super.key, this.size = 28, this.color, this.bars = 5});
  final double size;
  final Color? color;
  final int bars;
  @override
  State<EqualizerLoader> createState() => _EqualizerLoaderState();
}

class _EqualizerLoaderState extends State<EqualizerLoader> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    final barW = widget.size / (widget.bars * 1.7);
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < widget.bars; i++)
              Container(
                width: barW,
                height: widget.size * (0.25 + 0.75 * (0.5 + 0.5 * math.sin(_c.value * 2 * math.pi + i * 1.1)).abs()),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(barW),
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [color, Color.lerp(color, AppColors.secondary, 0.6)!],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Пульсирующая точка «в эфире» (Realtime, живые данные)
class PulseDot extends StatefulWidget {
  const PulseDot({super.key, this.color = AppColors.success, this.size = 8});
  final Color color;
  final double size;
  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.size * 3,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => Stack(alignment: Alignment.center, children: [
            Container(
              width: widget.size * (1 + 2 * _c.value),
              height: widget.size * (1 + 2 * _c.value),
              decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color.withValues(alpha: 0.35 * (1 - _c.value))),
            ),
            Container(
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(shape: BoxShape.circle, color: widget.color),
            ),
          ]),
        ),
      );
}

/// Плашка «LIVE» с пульсирующей точкой
class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key, required this.online});
  final bool online;
  @override
  Widget build(BuildContext context) {
    final color = online ? AppColors.success : AppColors.warning;
    return Tooltip(
      message: online ? 'Realtime: данные обновляются мгновенно' : 'Realtime: переподключение…',
      child: Container(
        padding: const EdgeInsets.only(right: 10),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          PulseDot(color: color, size: 7),
          Text(online ? 'LIVE' : 'OFFLINE',
              style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 1.2)),
        ]),
      ),
    );
  }
}

/// Лёгкий «подъём» карточки при наведении мыши (desktop/web)
class HoverLift extends StatefulWidget {
  const HoverLift({super.key, required this.child, this.scale = 1.015, this.glow});
  final Widget child;
  final double scale;
  final Color? glow;
  @override
  State<HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<HoverLift> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final glow = widget.glow ?? AppColors.primary;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: AnimatedScale(
        scale: _hover ? widget.scale : 1,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          decoration: BoxDecoration(
            borderRadius: AppRadius.card,
            boxShadow: [
              if (_hover) BoxShadow(color: glow.withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 8)),
            ],
          ),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Праздничный «взрыв» нот после успешной операции — поверх всего экрана, ~1.2 с.
void celebrate(BuildContext context, {Color color = AppColors.success, IconData icon = Icons.check_rounded}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(builder: (_) => _Burst(color: color, icon: icon, onDone: () => entry.remove()));
  overlay.insert(entry);
}

class _Burst extends StatefulWidget {
  const _Burst({required this.color, required this.icon, required this.onDone});
  final Color color;
  final IconData icon;
  final VoidCallback onDone;
  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  final _rnd = math.Random();
  late final List<(double, double, double, IconData)> _parts = [
    for (var i = 0; i < 14; i++)
      (
        i * 2 * math.pi / 14 + _rnd.nextDouble() * 0.3,
        110 + _rnd.nextDouble() * 90,
        14 + _rnd.nextDouble() * 12,
        [Icons.music_note_rounded, Icons.audiotrack_rounded, Icons.star_rounded][i % 3],
      ),
  ];

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final v = Curves.easeOutCubic.transform(_c.value);
            final fade = _c.value < 0.7 ? 1.0 : (1 - (_c.value - 0.7) / 0.3);
            final pop = Curves.elasticOut.transform((_c.value * 1.6).clamp(0.0, 1.0));
            return Center(
              child: SizedBox.square(
                dimension: 420,
                child: Stack(alignment: Alignment.center, children: [
                  for (final (ang, dist, size, icon) in _parts)
                    Transform.translate(
                      offset: Offset(math.cos(ang) * dist * v, math.sin(ang) * dist * v - 40 * v),
                      child: Opacity(
                        opacity: fade.clamp(0.0, 1.0),
                        child: Icon(icon, size: size, color: Color.lerp(widget.color, AppColors.primaryLight, (ang % 1))),
                      ),
                    ),
                  Opacity(
                    opacity: fade.clamp(0.0, 1.0),
                    child: Transform.scale(
                      scale: pop,
                      child: Container(
                        width: 86,
                        height: 86,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.color,
                          boxShadow: [BoxShadow(color: widget.color.withValues(alpha: 0.5), blurRadius: 30)],
                        ),
                        child: Icon(widget.icon, color: Colors.white, size: 48),
                      ),
                    ),
                  ),
                ]),
              ),
            );
          },
        ),
      );
}

/// Приветствие по времени суток
String greeting(String? name) {
  final h = DateTime.now().hour;
  final first = (name ?? '').trim().split(RegExp(r'\s+')).first;
  final g = h < 5
      ? 'Доброй ночи'
      : h < 12
          ? 'Доброе утро'
          : h < 18
              ? 'Добрый день'
              : 'Добрый вечер';
  return first.isEmpty ? g : '$g, $first';
}
