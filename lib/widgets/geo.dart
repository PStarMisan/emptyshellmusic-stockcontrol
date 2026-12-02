import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../core/theme.dart';
import '../data/models.dart';

/// Маршрут поставки на карте: поставщик → склад, грузовик в точке [progress] (0..1)
class DeliveryRoute {
  final LatLng from, to;
  final double progress;
  final String label;
  final Color color;
  final VoidCallback? onTap;
  const DeliveryRoute({
    required this.from,
    required this.to,
    required this.progress,
    required this.label,
    this.color = AppColors.primary,
    this.onTap,
  });

  /// Плавная дуга между точками (квадратичная кривая Безье) — смотрится как реальный маршрут
  List<LatLng> arc({int steps = 48}) => [for (var i = 0; i <= steps; i++) pointAt(i / steps)];

  LatLng pointAt(double t) {
    final dLat = to.latitude - from.latitude, dLng = to.longitude - from.longitude;
    final cLat = (from.latitude + to.latitude) / 2 - dLng * 0.18;
    final cLng = (from.longitude + to.longitude) / 2 + dLat * 0.18;
    final u = 1 - t;
    return LatLng(
      u * u * from.latitude + 2 * u * t * cLat + t * t * to.latitude,
      u * u * from.longitude + 2 * u * t * cLng + t * t * to.longitude,
    );
  }
}

/// Карта складов (OpenStreetMap / CARTO) с анимированными грузовиками поставок
class WarehouseMap extends StatelessWidget {
  const WarehouseMap({
    super.key,
    required this.warehouses,
    this.routes = const [],
    this.height = 320,
    this.highlightId,
    this.interactive = true,
  });
  final List<Warehouse> warehouses;
  final List<DeliveryRoute> routes;
  final double height;
  final String? highlightId;
  final bool interactive;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final whs = warehouses.where((w) => w.hasGeo).toList();
    final points = <LatLng>[
      for (final w in whs) LatLng(w.lat!, w.lng!),
      for (final r in routes) ...[r.from, r.to],
    ];
    if (points.isEmpty) {
      return SizedBox(
        height: height,
        child: const Center(child: Text('Координаты складов не заданы')),
      );
    }
    final bounds = LatLngBounds.fromPoints(points.length == 1 ? [points.first, points.first] : points);
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: SizedBox(
        height: height,
        child: FlutterMap(
          options: MapOptions(
            initialCameraFit: CameraFit.bounds(bounds: bounds, padding: const EdgeInsets.all(56), maxZoom: 13.5),
            backgroundColor: dark ? const Color(0xFF09141D) : const Color(0xFFF1ECE4),
            interactionOptions: InteractionOptions(
              flags: interactive ? InteractiveFlag.all & ~InteractiveFlag.rotate : InteractiveFlag.none,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: dark
                  ? 'https://{s}.basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png'
                  : 'https://{s}.basemaps.cartocdn.com/rastertiles/voyager/{z}/{x}/{y}.png',
              subdomains: const ['a', 'b', 'c', 'd'],
              userAgentPackageName: 'kz.emptyshellmusic.stockcontrol',
              maxNativeZoom: 19,
            ),
            for (final r in routes) ...[
              PolylineLayer(polylines: [
                Polyline(
                  points: r.arc(),
                  strokeWidth: 3,
                  color: r.color.withValues(alpha: 0.55),
                  pattern: StrokePattern.dashed(segments: const [10, 8]),
                ),
              ]),
              _TruckLayer(route: r),
            ],
            MarkerLayer(markers: [
              for (final w in whs)
                Marker(
                  point: LatLng(w.lat!, w.lng!),
                  width: 170,
                  height: 74,
                  child: _WarehousePin(w, highlight: w.id == highlightId),
                ),
            ]),
            SimpleAttributionWidget(
              source: const Text('OpenStreetMap, CARTO', style: TextStyle(fontSize: 10)),
              backgroundColor: (dark ? Colors.black : Colors.white).withValues(alpha: 0.55),
            ),
          ],
        ),
      ),
    );
  }
}

class _WarehousePin extends StatelessWidget {
  const _WarehousePin(this.w, {this.highlight = false});
  final Warehouse w;
  final bool highlight;

  IconData get _icon => switch (w.code) {
        'SHOP' => Icons.storefront_rounded,
        'ONLINE' => Icons.cloud_sync_rounded,
        _ => Icons.warehouse_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: '${w.name}\n${w.address ?? ''}',
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        _Pulse(
          active: highlight,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: AppColors.brandGradient,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.6), blurRadius: 14)],
            ),
            child: Icon(_icon, color: Colors.white, size: 20),
          ),
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: const Color(0xE612354E), borderRadius: BorderRadius.circular(99)),
          child: Text(w.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

class _Pulse extends StatefulWidget {
  const _Pulse({required this.child, this.active = true});
  final Widget child;
  final bool active;
  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, child) => Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          if (widget.active)
            Container(
              width: 38 + 30 * _c.value,
              height: 38 + 30 * _c.value,
              decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.primary.withValues(alpha: 0.35 * (1 - _c.value))),
            ),
          child!,
        ]),
        child: widget.child,
      );
}

/// Слой с грузовиком: при открытии карты грузовик «доезжает» от поставщика до текущей точки маршрута,
/// дальше слегка покачивается — едет.
class _TruckLayer extends StatefulWidget {
  const _TruckLayer({required this.route});
  final DeliveryRoute route;
  @override
  State<_TruckLayer> createState() => _TruckLayerState();
}

class _TruckLayerState extends State<_TruckLayer> with TickerProviderStateMixin {
  late final AnimationController _drive = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))
    ..forward();
  late final AnimationController _bob = AnimationController(vsync: this, duration: const Duration(milliseconds: 700))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _drive.dispose();
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.route;
    final westward = r.to.longitude < r.from.longitude;
    return AnimatedBuilder(
      animation: Listenable.merge([_drive, _bob]),
      builder: (context, _) {
        final t = Curves.easeInOutCubic.transform(_drive.value) * r.progress;
        final traveled = <LatLng>[for (var i = 0; i <= 30; i++) r.pointAt(t * i / 30)];
        return Stack(fit: StackFit.expand, children: [
          PolylineLayer(polylines: [
            Polyline(points: traveled, strokeWidth: 4.5, color: r.color, borderStrokeWidth: 2, borderColor: Colors.white24),
          ]),
          MarkerLayer(markers: [
            Marker(
              point: r.from,
              width: 26,
              height: 26,
              child: Tooltip(
                message: r.label,
                child: Container(
                  decoration: BoxDecoration(color: const Color(0xFF12354E), shape: BoxShape.circle, border: Border.all(color: r.color, width: 2)),
                  child: Icon(Icons.factory_rounded, size: 14, color: r.color),
                ),
              ),
            ),
            Marker(
              point: r.pointAt(t),
              width: 44,
              height: 44,
              child: GestureDetector(
                onTap: r.onTap,
                child: Tooltip(
                  message: r.label,
                  child: Transform.translate(
                    offset: Offset(0, -2 * _bob.value),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: r.color.withValues(alpha: 0.6), blurRadius: 12)],
                      ),
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.diagonal3Values(westward ? -1.0 : 1.0, 1.0, 1.0),
                        child: Icon(Icons.local_shipping_rounded, color: r.color, size: 24),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ]),
        ]);
      },
    );
  }
}

/// Мини-анимация поставки для списков: дорога, бегущая разметка и грузовик, который едет
/// со склада поставщика к нашему складу. [progress] 0..1.
class TruckProgress extends StatefulWidget {
  const TruckProgress({super.key, required this.progress, this.delivered = false, this.color = AppColors.primary, this.height = 40});
  final double progress;
  final bool delivered;
  final Color color;
  final double height;
  @override
  State<TruckProgress> createState() => _TruckProgressState();
}

class _TruckProgressState extends State<TruckProgress> with TickerProviderStateMixin {
  late final AnimationController _road = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final AnimationController _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();

  @override
  void initState() {
    super.initState();
    if (!widget.delivered) _road.repeat();
  }

  @override
  void dispose() {
    _road.dispose();
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final target = widget.delivered ? 1.0 : widget.progress.clamp(0.0, 1.0);
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(builder: (context, c) {
        const iconW = 26.0;
        final roadW = c.maxWidth - iconW * 2 - 8;
        return AnimatedBuilder(
          animation: Listenable.merge([_road, _enter]),
          builder: (context, _) {
            final p = Curves.easeOutCubic.transform(_enter.value) * target;
            final bob = widget.delivered ? 0.0 : math.sin(_road.value * 2 * math.pi) * 1.2;
            return Stack(clipBehavior: Clip.none, children: [
              Positioned(left: 0, top: widget.height / 2 - 11, child: Icon(Icons.factory_outlined, size: 22, color: scheme.onSurfaceVariant)),
              Positioned(
                right: 0,
                top: widget.height / 2 - 12,
                child: Icon(Icons.warehouse_rounded, size: 24, color: widget.delivered ? AppColors.success : widget.color),
              ),
              // дорога
              Positioned(
                left: iconW + 4,
                width: roadW,
                top: widget.height / 2 + 6,
                height: 6,
                child: CustomPaint(painter: _RoadPainter(_road.value, p, widget.color, scheme.outlineVariant)),
              ),
              // грузовик
              Positioned(
                left: iconW + 4 + (roadW - 28) * p,
                top: widget.height / 2 - 18 + bob,
                child: Icon(widget.delivered ? Icons.check_circle_rounded : Icons.local_shipping_rounded,
                    size: 28, color: widget.delivered ? AppColors.success : widget.color),
              ),
              if (!widget.delivered)
                for (var i = 0; i < 3; i++)
                  Positioned(
                    left: iconW + 4 + (roadW - 28) * p - 6 - i * 7 - (_road.value * 6),
                    top: widget.height / 2 - 2 - i * 2,
                    child: Opacity(
                      opacity: (0.45 - i * 0.14) * (1 - _road.value * 0.5),
                      child: Container(
                        width: 5 + i * 1.5,
                        height: 5 + i * 1.5,
                        decoration: BoxDecoration(shape: BoxShape.circle, color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ),
            ]);
          },
        );
      }),
    );
  }
}

class _RoadPainter extends CustomPainter {
  _RoadPainter(this.shift, this.progress, this.color, this.base);
  final double shift, progress;
  final Color color, base;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(3));
    canvas.drawRRect(r, Paint()..color = base);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width * progress, size.height), const Radius.circular(3)),
      Paint()..shader = LinearGradient(colors: [color.withValues(alpha: 0.4), color]).createShader(Offset.zero & size),
    );
    // бегущая разметка
    final dash = Paint()
      ..color = Colors.white.withValues(alpha: 0.55)
      ..strokeWidth = 1.4;
    const step = 14.0;
    for (var x = -step + shift * step; x < size.width; x += step) {
      if (x < 0) continue;
      canvas.drawLine(Offset(x, size.height / 2), Offset(math.min(x + 6, size.width), size.height / 2), dash);
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.shift != shift || old.progress != progress || old.color != color;
}
