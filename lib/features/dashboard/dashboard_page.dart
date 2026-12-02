import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/fx.dart';
import '../../widgets/geo.dart';
import '../../widgets/home_banner.dart';
import '../../widgets/movement_tile.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';
import '../catalog/catalog_page.dart';
import '../operations/operations_page.dart';
import '../purchases/order_page.dart';

class DashboardData {
  final Kpi kpi;
  final List<ChartPoint> chart;
  final List<CategoryShare> shares;
  final List<Movement> recent;
  final List<PurchaseOrder> transit;
  const DashboardData(this.kpi, this.chart, this.shares, this.recent, this.transit);
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _days = 7;

  Future<DashboardData> _load() async {
    final app = context.appRead;
    final repo = app.repo;
    final wh = app.selectedWarehouseId;
    final r = await Future.wait([
      repo.kpi(wh),
      repo.chart(wh, _days),
      repo.categoryShares(wh, _days < 30 ? 30 : _days),
      repo.movements(warehouseId: wh, limit: 8),
      repo.purchaseOrders(),
    ]);
    final transit = (r[4] as List<PurchaseOrder>)
        .where((o) => o.inTransit && (wh == null || o.warehouseId == wh))
        .toList()
      ..sort((a, b) => (a.expectedDate ?? DateTime(2100)).compareTo(b.expectedDate ?? DateTime(2100)));
    return DashboardData(r[0] as Kpi, r[1] as List<ChartPoint>, r[2] as List<CategoryShare>, r[3] as List<Movement>, transit);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Дашборд'),
        actions: [
          ValueListenableBuilder<bool>(
            valueListenable: app.realtime.connected,
            builder: (_, ok, _) => LiveBadge(online: ok),
          ),
          const SizedBox(width: AppSpacing.sm),
          WarehouseFilter(value: app.selectedWarehouseId, onChanged: app.selectWarehouse),
          const SizedBox(width: AppSpacing.md),
        ],
      ),
      body: Loader<DashboardData>(
        load: _load,
        deps: [app.selectedWarehouseId, _days],
        reloadOn: const {'stock_balances', 'stock_movements', 'requests', 'purchase_orders', 'inventory_sessions'},
        skeleton: const SkeletonGrid(),
        builder: (context, d, _) => _content(context, d),
      ),
    );
  }

  Widget _content(BuildContext context, DashboardData d) {
    final k = d.kpi;
    final app = context.app;
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 1100 ? 4 : 2;
      final wide = c.maxWidth >= 1000;
      final kpis = [
        KpiCard(
          title: 'Стоимость запасов (закупка)',
          value: Fmt.moneyCompact(k.stockValue),
          numeric: k.stockValue,
          format: Fmt.moneyCompact,
          icon: Icons.account_balance_wallet_rounded,
          color: AppColors.primary,
          subtitle: 'в рознице ${Fmt.moneyCompact(k.retailValue)}',
        ),
        KpiCard(
          title: 'Позиций в наличии',
          value: '${k.positions}',
          numeric: k.positions.toDouble(),
          format: (v) => v.round().toString(),
          icon: Icons.inventory_2_rounded,
          color: AppColors.secondary,
          onTap: () => _push(const CatalogPage(initialLevel: StockLevel.ok, standalone: true)),
        ),
        KpiCard(
          title: 'К закупке (ниже минимума)',
          value: '${k.deficit}',
          numeric: k.deficit.toDouble(),
          format: (v) => v.round().toString(),
          icon: Icons.trending_down_rounded,
          color: AppColors.warning,
          onTap: () => _push(const CatalogPage(initialLevel: StockLevel.low, standalone: true)),
        ),
        KpiCard(
          title: 'Нет в наличии',
          value: '${k.outOfStock}',
          numeric: k.outOfStock.toDouble(),
          format: (v) => v.round().toString(),
          icon: Icons.remove_shopping_cart_rounded,
          color: AppColors.danger,
          onTap: () => _push(const CatalogPage(initialLevel: StockLevel.out, standalone: true)),
        ),
      ];
      final chartCard = AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('Движение товаров', style: Theme.of(context).textTheme.titleMedium)),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 7, label: Text('7 дн')),
                ButtonSegment(value: 14, label: Text('14 дн')),
                ButtonSegment(value: 30, label: Text('30 дн')),
              ],
              selected: {_days},
              onSelectionChanged: (s) => setState(() => _days = s.first),
            ),
          ]),
          const SizedBox(height: 4),
          Row(children: [
            _legend(AppColors.success, 'Приход'),
            const SizedBox(width: 16),
            _legend(AppColors.primary, 'Расход'),
            const Spacer(),
            Text('${d.chart.fold<int>(0, (s, p) => s + p.operations)} операций',
                style: Theme.of(context).textTheme.bodySmall),
          ]),
          const SizedBox(height: AppSpacing.lg),
          SizedBox(height: 240, child: MovementChart(points: d.chart)),
        ]),
      );
      final pieCard = AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Расход по категориям', style: Theme.of(context).textTheme.titleMedium),
          Text('за ${math.max(_days, 30)} дней, операций', style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: AppSpacing.md),
          if (d.shares.isEmpty)
            const SizedBox(height: 200, child: EmptyState(title: 'Расхода не было', illustration: Illustration.notes))
          else
            CategoryPie(shares: d.shares),
        ]),
      );
      final recentCard = AppCard(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SectionHeader('Последние операции',
              padding: EdgeInsets.zero,
              trailing: TextButton(
                  onPressed: () => _push(const OperationsPage(standalone: true)), child: const Text('Весь журнал'))),
          if (d.recent.isEmpty)
            const Padding(padding: EdgeInsets.all(24), child: Text('Операций пока нет'))
          else
            for (var i = 0; i < d.recent.length; i++) FadeIn(index: i, child: MovementTile(d.recent[i])),
        ]),
      );
      final chips = Wrap(spacing: 8, runSpacing: 8, children: [
        _miniStat(Icons.bolt_rounded, 'Операций сегодня', k.movementsToday, AppColors.info),
        _miniStat(Icons.assignment_rounded, 'Заявок в работе', k.pendingRequests, AppColors.secondary),
        _miniStat(Icons.local_shipping_rounded, 'Ожидаемых поставок', k.openOrders, AppColors.success),
        _miniStat(Icons.fact_check_rounded, 'Инвентаризаций на подтверждении', k.pendingInventories, AppColors.warning),
      ]);
      return ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          FadeIn(
            index: 0,
            child: HomeBanner(
              subtitle: 'Склад EmptyShellMusic: остатки, поставки и заявки в реальном времени',
              stats: [
                BannerStat(Icons.bolt_rounded, '${k.movementsToday}', 'операций сегодня'),
                BannerStat(Icons.local_shipping_rounded, '${d.transit.length}', 'поставок в пути'),
                BannerStat(Icons.assignment_rounded, '${k.pendingRequests}', 'заявок в работе'),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (app.selectedWarehouseId != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Text('Склад: ${app.warehouseName(app.selectedWarehouseId)}',
                  style: Theme.of(context).textTheme.labelLarge),
            ),
          GridView(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              mainAxisSpacing: AppSpacing.md,
              crossAxisSpacing: AppSpacing.md,
              // Фиксированная высота карточки: на широких экранах KPI не растягиваются.
              mainAxisExtent: cols == 4 ? 158 : 184,
            ),
            children: [for (var i = 0; i < kpis.length; i++) FadeIn(index: i, child: kpis[i])],
          ),
          const SizedBox(height: AppSpacing.md),
          chips,
          const SizedBox(height: AppSpacing.md),
          if (wide)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 3, child: chartCard),
              const SizedBox(width: AppSpacing.md),
              Expanded(flex: 2, child: pieCard),
            ])
          else ...[
            chartCard,
            const SizedBox(height: AppSpacing.md),
            pieCard,
          ],
          if (d.transit.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            _deliveriesCard(d.transit),
          ],
          const SizedBox(height: AppSpacing.md),
          recentCard,
        ],
      );
    });
  }

  /// Поставки в пути: карта с грузовиками, которые едут от поставщиков к складам
  Widget _deliveriesCard(List<PurchaseOrder> list) {
    final app = context.app;
    final t = Theme.of(context).textTheme;
    final whById = {for (final w in app.warehouses) w.id: w};
    final routes = <DeliveryRoute>[
      for (final o in list)
        if (o.supplier?.lat != null && o.supplier?.lng != null && (whById[o.warehouseId]?.hasGeo ?? false))
          DeliveryRoute(
            from: LatLng(o.supplier!.lat!, o.supplier!.lng!),
            to: LatLng(whById[o.warehouseId]!.lat!, whById[o.warehouseId]!.lng!),
            progress: o.transitProgress,
            label: '${o.number} · ${o.supplierName ?? ''}',
            color: (o.daysLeft ?? 0) < 0 ? AppColors.danger : AppColors.primary,
            onTap: () => _push(OrderPage(orderId: o.id)),
          ),
    ];
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
          child: Row(children: [
            const Icon(Icons.local_shipping_rounded, color: AppColors.primary),
            const SizedBox(width: 8),
            Expanded(child: Text('Поставки в пути · ${list.length}', style: t.titleMedium)),
            Text('карта складов', style: t.bodySmall),
          ]),
        ),
        WarehouseMap(warehouses: app.warehouses, routes: routes, height: 340),
        const SizedBox(height: AppSpacing.sm),
        for (final o in list.take(4))
          InkWell(
            borderRadius: BorderRadius.circular(AppRadius.md),
            onTap: () => _push(OrderPage(orderId: o.id)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(children: [
                SizedBox(
                  width: 150,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(o.number, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(o.supplierName ?? '', maxLines: 1, overflow: TextOverflow.ellipsis, style: t.labelSmall),
                  ]),
                ),
                Expanded(child: TruckProgress(progress: o.transitProgress, height: 34)),
                const SizedBox(width: 10),
                SizedBox(
                  width: 92,
                  child: Text(
                    switch (o.daysLeft) {
                      null => 'в пути',
                      0 => 'сегодня',
                      1 => 'завтра',
                      final d when d < 0 => 'опоздание ${-d} дн.',
                      final d => 'через $d дн.',
                    },
                    textAlign: TextAlign.end,
                    style: t.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700, color: (o.daysLeft ?? 0) < 0 ? AppColors.danger : null),
                  ),
                ),
              ]),
            ),
          ),
      ]),
    );
  }

  void _push(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Widget _legend(Color c, String label) => Row(children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ]);

  Widget _miniStat(IconData icon, String label, int value, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text('$label: ', style: Theme.of(context).textTheme.bodySmall),
          Text('$value', style: TextStyle(fontWeight: FontWeight.w700, color: color)),
        ]),
      );
}

/// Столбчатая диаграмма прихода/расхода по дням
class MovementChart extends StatelessWidget {
  const MovementChart({super.key, required this.points});
  final List<ChartPoint> points;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxV = points.fold<double>(1, (m, p) => math.max(m, math.max(p.incoming, p.outgoing)));
    final maxY = (maxV * 1.15).ceilToDouble();
    final step = points.length > 14 ? (points.length / 7).ceil() : 1;
    final barW = points.length > 14 ? 5.0 : 11.0;
    return BarChart(
      BarChartData(
        maxY: maxY,
        alignment: BarChartAlignment.spaceAround,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: maxY / 4,
          getDrawingHorizontalLine: (_) => FlLine(color: scheme.outlineVariant, strokeWidth: 1, dashArray: [4, 4]),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => scheme.inverseSurface,
            getTooltipItem: (group, gi, rod, ri) {
              final p = points[group.x];
              return BarTooltipItem(
                '${Fmt.dayMonth(p.day)}\n${ri == 0 ? 'Приход' : 'Расход'}: ${Fmt.qty(rod.toY)}',
                TextStyle(color: scheme.onInverseSurface, fontWeight: FontWeight.w600, fontSize: 12),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 44,
              interval: maxY / 4,
              getTitlesWidget: (v, meta) => Text(Fmt.qty(v.roundToDouble()),
                  style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant)),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              getTitlesWidget: (v, meta) {
                final i = v.toInt();
                if (i < 0 || i >= points.length || i % step != 0) return const SizedBox.shrink();
                final d = points[i].day;
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(points.length <= 7 ? Fmt.weekday(d) : '${d.day}.${d.month.toString().padLeft(2, '0')}',
                      style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant)),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (var i = 0; i < points.length; i++)
            BarChartGroupData(x: i, barsSpace: 3, barRods: [
              BarChartRodData(
                toY: points[i].incoming,
                width: barW,
                color: AppColors.success,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
              ),
              BarChartRodData(
                toY: points[i].outgoing,
                width: barW,
                gradient: const LinearGradient(
                    colors: [AppColors.secondary, AppColors.primary], begin: Alignment.bottomCenter, end: Alignment.topCenter),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ]),
        ],
      ),
      duration: const Duration(milliseconds: 450),
    );
  }
}

class CategoryPie extends StatefulWidget {
  const CategoryPie({super.key, required this.shares});
  final List<CategoryShare> shares;
  @override
  State<CategoryPie> createState() => _CategoryPieState();
}

class _CategoryPieState extends State<CategoryPie> {
  int _touched = -1;
  @override
  Widget build(BuildContext context) {
    final total = widget.shares.fold<int>(0, (s, e) => s + e.operations);
    return Column(children: [
      SizedBox(
        height: 180,
        child: PieChart(
          PieChartData(
            sectionsSpace: 2,
            centerSpaceRadius: 46,
            pieTouchData: PieTouchData(touchCallback: (event, resp) {
              setState(() => _touched = resp?.touchedSection?.touchedSectionIndex ?? -1);
            }),
            sections: [
              for (var i = 0; i < widget.shares.length; i++)
                PieChartSectionData(
                  value: widget.shares[i].operations.toDouble(),
                  color: AppColors.fromHex(widget.shares[i].color),
                  radius: _touched == i ? 46 : 38,
                  title: total == 0 ? '' : '${(widget.shares[i].operations * 100 / total).round()}%',
                  titleStyle: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700),
                ),
            ],
          ),
          duration: const Duration(milliseconds: 400),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      for (final s in widget.shares.take(6))
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(children: [
            Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(color: AppColors.fromHex(s.color), borderRadius: BorderRadius.circular(3))),
            const SizedBox(width: 8),
            Expanded(child: Text(s.name, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis)),
            Text('${s.operations}', style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        ),
    ]);
  }
}
