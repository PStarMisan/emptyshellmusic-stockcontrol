import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/geo.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';
import '../catalog/product_page.dart';
import 'order_create_page.dart';
import 'order_page.dart';
import 'suppliers_tab.dart';

/// Закупки: рекомендации, заказы поставщикам, поставщики.
/// Для кладовщика — ожидаемые поставки и приёмка.
class PurchasesPage extends StatelessWidget {
  const PurchasesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    if (app.role == UserRole.storekeeper) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ожидаемые поставки')),
        body: const OrdersTab(receivingOnly: true),
      );
    }
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Закупки'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(icon: Icon(Icons.auto_awesome_rounded), text: 'Рекомендации'),
              Tab(icon: Icon(Icons.receipt_long_rounded), text: 'Заказы'),
              Tab(icon: Icon(Icons.storefront_rounded), text: 'Поставщики'),
            ],
          ),
        ),
        body: const TabBarView(children: [RecommendationsTab(), OrdersTab(), SuppliersTab()]),
      ),
    );
  }
}

class RecommendationsTab extends StatefulWidget {
  const RecommendationsTab({super.key});
  @override
  State<RecommendationsTab> createState() => _RecommendationsTabState();
}

class _RecommendationsTabState extends State<RecommendationsTab> {
  int _period = 14;
  String? _warehouseId;
  final Set<String> _selected = {};

  @override
  Widget build(BuildContext context) {
    return Loader<List<Recommendation>>(
      deps: [_period, _warehouseId],
      reloadOn: const {'stock_balances', 'purchase_orders'},
      load: () => context.repo.recommendations(warehouseId: _warehouseId, period: _period),
      builder: (context, list, _) {
        final chosen = list.where((r) => _selected.contains(r.productId)).toList();
        final total = (chosen.isEmpty ? list : chosen).fold<double>(0, (s, r) => s + r.cost);
        return Stack(children: [
          ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 120), children: [
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  const Icon(Icons.functions_rounded, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Закуп = max(0, расход/день × период + страх. запас − остаток − в пути)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600))),
                ]),
                const SizedBox(height: 4),
                Text('Расход — выдачи и списания за 30 календарных дней (перемещения не учитываются). '
                    'Штучные товары округляются вверх.', style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: AppSpacing.md),
                Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 7, label: Text('7 дней')),
                      ButtonSegment(value: 14, label: Text('14 дней')),
                      ButtonSegment(value: 30, label: Text('30 дней')),
                    ],
                    selected: {_period},
                    onSelectionChanged: (s) => setState(() => _period = s.first),
                  ),
                  WarehouseFilter(value: _warehouseId, onChanged: (v) => setState(() => _warehouseId = v)),
                ]),
              ]),
            ),
            const SizedBox(height: AppSpacing.md),
            if (list.isEmpty)
              const SizedBox(
                height: 320,
                child: EmptyState(
                  illustration: Illustration.notes,
                  title: 'Закупать нечего',
                  message: 'Запасов хватает на выбранный период с учётом ожидаемых поставок',
                ),
              ),
            for (var i = 0; i < list.length; i++) FadeIn(index: i, child: _tile(context, list[i])),
          ]),
          if (list.isNotEmpty)
            Positioned(
              left: AppSpacing.lg,
              right: AppSpacing.lg,
              bottom: AppSpacing.lg,
              child: Material(
                elevation: 6,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                        Text(chosen.isEmpty ? 'Все рекомендации: ${list.length}' : 'Выбрано: ${chosen.length}',
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('≈ ${Fmt.money(total)}', style: Theme.of(context).textTheme.bodySmall),
                      ]),
                    ),
                    FilledButton.icon(
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => OrderCreatePage(prefill: chosen.isEmpty ? list : chosen, warehouseId: _warehouseId))),
                      icon: const Icon(Icons.add_shopping_cart_rounded),
                      label: const Text('Создать заказ'),
                    ),
                  ]),
                ),
              ),
            ),
        ]);
      },
    );
  }

  Widget _tile(BuildContext context, Recommendation r) {
    final t = Theme.of(context).textTheme;
    final selected = _selected.contains(r.productId);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProductPage(productId: r.productId))),
        child: Row(children: [
          Checkbox(
            value: selected,
            onChanged: (v) => setState(() => v == true ? _selected.add(r.productId) : _selected.remove(r.productId)),
          ),
          ProductThumb(imagePath: r.imagePath, size: 44),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                'Остаток ${Fmt.qty(r.stock)} · расход ${Fmt.qty(r.avgDaily)}/день · страх. ${Fmt.qty(r.safetyStock)}'
                '${r.expectedIn > 0 ? ' · в пути ${Fmt.qty(r.expectedIn)}' : ''}',
                style: t.bodySmall,
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('+${Fmt.qtyUnit(r.recommended, r.unit)}',
                style: t.titleSmall?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800)),
            if (r.lastPrice != null) Text(Fmt.money(r.cost), style: t.labelSmall),
          ]),
        ]),
      ),
    );
  }
}

class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key, this.receivingOnly = false});
  final bool receivingOnly;
  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  String? _status;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final statuses = widget.receivingOnly ? ['ordered', 'partial', 'received'] : PurchaseOrder.statusTitles.keys.toList();
    return Scaffold(
      floatingActionButton: widget.receivingOnly
          ? null
          : FloatingActionButton.extended(
              heroTag: 'new-order',
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const OrderCreatePage())),
              icon: const Icon(Icons.add),
              label: const Text('Заказ'),
            ),
      body: Column(children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: const Text('Все'), selected: _status == null, onSelected: (_) => setState(() => _status = null)),
              ),
              for (final s in statuses)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    label: Text(PurchaseOrder.statusTitles[s]!),
                    selected: _status == s,
                    onSelected: (_) => setState(() => _status = s),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: Loader<List<PurchaseOrder>>(
            deps: [_status],
            reloadOn: const {'purchase_orders'},
            load: () async {
              final all = await context.repo.purchaseOrders(status: _status);
              return widget.receivingOnly ? all.where((o) => statuses.contains(o.status)).toList() : all;
            },
            isEmpty: (l) => l.isEmpty,
            empty: const EmptyState(illustration: Illustration.box, title: 'Заказов нет'),
            builder: (context, list, _) => ListView.separated(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, 96),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) => FadeIn(index: i, child: _orderCard(context, list[i], app.canSeeCosts)),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _orderCard(BuildContext context, PurchaseOrder o, bool prices) {
    final t = Theme.of(context).textTheme;
    final app = context.app;
    final qty = o.items.fold<double>(0, (s, i) => s + i.quantity);
    final rec = o.items.fold<double>(0, (s, i) => s + i.receivedQuantity);
    final overdue = o.canReceive && o.expectedDate != null && o.expectedDate!.isBefore(DateTime.now().subtract(const Duration(days: 1)));
    return AppCard(
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OrderPage(orderId: o.id))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(o.number, style: t.titleMedium),
          const SizedBox(width: 8),
          StatusChip(o.statusTitle, color: statusColor(o.status)),
          if (overdue) ...[const SizedBox(width: 6), const StatusChip('просрочен', color: AppColors.danger)],
          const Spacer(),
          if (prices && o.items.isNotEmpty) Text(Fmt.money(o.total), style: t.titleSmall),
        ]),
        const SizedBox(height: 4),
        Text('${o.supplierName ?? ''} → ${app.warehouseName(o.warehouseId)}', style: t.bodyMedium),
        Text(
          'Создан ${Fmt.date(o.createdAt)} · ожидается ${Fmt.date(o.expectedDate)}'
          '${o.items.isNotEmpty ? ' · позиций ${o.items.length}' : ''}',
          style: t.bodySmall,
        ),
        // Грузовик едет от поставщика к складу (для отправленных и полученных заказов)
        if (o.inTransit || o.status == 'received') ...[
          const SizedBox(height: 6),
          TruckProgress(
            progress: o.transitProgress,
            delivered: o.status == 'received',
            color: overdue ? AppColors.danger : AppColors.primary,
          ),
          Text(_eta(o, overdue), style: t.labelSmall?.copyWith(color: overdue ? AppColors.danger : null)),
        ],
        if (o.items.isNotEmpty && (o.status == 'partial' || o.status == 'ordered')) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: qty == 0 ? 0 : rec / qty, minHeight: 6),
          ),
          const SizedBox(height: 2),
          Text('Получено ${Fmt.qty(rec)} из ${Fmt.qty(qty)}', style: t.labelSmall),
        ],
      ]),
    );
  }

  static String _eta(PurchaseOrder o, bool overdue) {
    if (o.status == 'received') return 'Доставлено ${Fmt.date(o.closedAt)}';
    final carrier = o.carrier == null ? '' : ' · ${o.carrier}';
    final d = o.daysLeft;
    if (d == null) return 'В пути$carrier';
    if (overdue || d < 0) return 'Опаздывает на ${-d} ${Fmt.plural(-d, 'день', 'дня', 'дней')}$carrier';
    if (d == 0) return 'Прибудет сегодня$carrier';
    if (d == 1) return 'Прибудет завтра$carrier';
    return 'В пути · ещё $d ${Fmt.plural(d, 'день', 'дня', 'дней')}$carrier';
  }
}
