import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/movement_tile.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';
import '../operations/operation_form_page.dart';
import 'product_edit_page.dart';

class ProductData {
  final Product product;
  final double? cost;
  final List<Movement> history;
  const ProductData(this.product, this.cost, this.history);
}

/// Карточка товара: фото, артикул, штрихкод, цены, остатки и места хранения по складам, история
class ProductPage extends StatelessWidget {
  const ProductPage({super.key, required this.productId});
  final String productId;

  Future<ProductData> _load(BuildContext context) async {
    final app = context.appRead;
    final repo = app.repo;
    final p = await repo.product(productId);
    if (p == null) throw Exception('NOT_FOUND: товар не найден');
    final cost = app.canSeeCosts ? await repo.productCost(productId) : null;
    final history = app.role == UserRole.employee
        ? <Movement>[]
        : await repo.movements(productId: productId, limit: 30);
    return ProductData(p, cost, history);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Карточка товара')),
      body: Loader<ProductData>(
        load: () => _load(context),
        reloadOn: const {'stock_balances', 'stock_movements', 'products'},
        skeleton: const SkeletonList(count: 6),
        builder: (context, d, reload) => LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth >= 900;
          final info = _info(context, d, reload);
          final stock = _stock(context, d.product);
          final history = _history(context, d);
          return ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: [
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: info),
                const SizedBox(width: AppSpacing.lg),
                Expanded(child: Column(children: [stock, const SizedBox(height: AppSpacing.lg), history])),
              ])
            else ...[
              info,
              const SizedBox(height: AppSpacing.lg),
              stock,
              const SizedBox(height: AppSpacing.lg),
              history,
            ],
          ]);
        }),
      ),
    );
  }

  Widget _info(BuildContext context, ProductData d, Future<void> Function() reload) {
    final p = d.product;
    final app = context.app;
    final t = Theme.of(context).textTheme;
    final cat = app.category(p.categoryId);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Center(
          child: Stack(children: [
            Hero(
              tag: 'product-${p.id}',
              child: ProductThumb(imagePath: p.imagePath, categoryId: p.categoryId, size: 220, radius: 24),
            ),
            if (app.canEditCatalog)
              Positioned(
                right: 8,
                bottom: 8,
                child: IconButton.filledTonal(
                  tooltip: 'Загрузить фото',
                  icon: const Icon(Icons.photo_camera_outlined),
                  onPressed: () => _uploadPhoto(context, p, reload),
                ),
              ),
          ]),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (app.canEditCatalog)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Редактировать'),
              onPressed: () async {
                await Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => ProductEditPage(product: p, cost: d.cost)));
                reload();
              },
            ),
          ),
        if (p.brand != null) Text(p.brand!.toUpperCase(), style: t.labelMedium?.copyWith(letterSpacing: 1.2, color: Theme.of(context).colorScheme.primary)),
        Text(p.name, style: t.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        Wrap(spacing: 6, runSpacing: 6, children: [
          StatusChip(levelTitle(p.level), color: levelColor(p.level)),
          if (cat != null) StatusChip(cat.name, color: AppColors.fromHex(cat.color), icon: categoryIcon(cat.icon)),
          StatusChip(switch (p.consumption) { 'high' => 'Высокий расход', 'low' => 'Низкий расход', _ => 'Средний расход' },
              color: AppColors.info),
          if (p.isDigital) const StatusChip('Виртуальная покупка', color: AppColors.violet, icon: Icons.cloud_download_outlined),
        ]),
        const SizedBox(height: AppSpacing.md),
        if (p.description != null) Text(p.description!, style: t.bodyMedium),
        const Divider(height: 32),
        InfoRow('Артикул', p.sku),
        InfoRow('Штрихкод', p.barcode),
        InfoRow('Единица', Fmt.unitName(p.unit)),
        InfoRow('Цена продажи', Fmt.money(p.salePrice)),
        if (app.canSeeCosts)
          InfoRow('Закупочная цена', null,
              valueWidget: Row(children: [
                Text(Fmt.money(d.cost), style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(width: 6),
                const Icon(Icons.lock_outline_rounded, size: 14),
              ])),
        InfoRow('Минимальный остаток', Fmt.qtyUnit(p.minStock, p.unit)),
        InfoRow('Страховой запас', Fmt.qtyUnit(p.safetyStock, p.unit)),
        if (app.canOperate) ...[
          const Divider(height: 32),
          Text('Операции', style: t.titleMedium),
          const SizedBox(height: AppSpacing.sm),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final type in [MovementType.receipt, MovementType.issue, MovementType.writeoff, MovementType.transfer, MovementType.ret])
              OutlinedButton.icon(
                icon: Icon(movementIcon(type), color: movementColor(type), size: 18),
                label: Text(type.title),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => OperationFormPage(initialType: type, product: p))),
              ),
          ]),
        ],
      ]),
    );
  }

  Widget _stock(BuildContext context, Product p) {
    final app = context.app;
    final t = Theme.of(context).textTheme;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Остатки по складам', style: t.titleMedium)),
          Text('Всего: ', style: t.bodySmall),
          AnimatedQty(p.totalStock, unit: p.unit, style: t.titleMedium),
        ]),
        const SizedBox(height: AppSpacing.sm),
        if (p.balances.isEmpty)
          const Padding(padding: EdgeInsets.all(16), child: Text('Товар не хранится на доступных вам складах')),
        for (final b in p.balances)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.warehouse_rounded, color: b.isOut ? AppColors.danger : (b.isLow ? AppColors.warning : AppColors.success)),
            title: Text(app.warehouseName(b.warehouseId)),
            subtitle: Text('Место: ${b.location ?? '—'} · мин. ${Fmt.qty(b.minQuantity)}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              AnimatedQty(b.quantity, unit: p.unit, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              if (app.role == UserRole.manager || app.role == UserRole.storekeeper)
                IconButton(
                  tooltip: 'Минимум и место хранения',
                  icon: const Icon(Icons.tune_rounded, size: 20),
                  onPressed: () => _editBalance(context, p, b),
                ),
            ]),
          ),
      ]),
    );
  }

  Widget _history(BuildContext context, ProductData d) {
    if (context.app.role == UserRole.employee) return const SizedBox.shrink();
    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.sm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SectionHeader('История движения', padding: EdgeInsets.zero),
        if (d.history.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Движений нет')),
        for (var i = 0; i < d.history.length; i++)
          FadeIn(index: i, child: MovementTile(d.history[i], showProduct: false)),
      ]),
    );
  }

  Future<void> _uploadPhoto(BuildContext context, Product p, Future<void> Function() reload) async {
    final repo = context.repo;
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1200, imageQuality: 85);
      if (x == null) return;
      final bytes = await x.readAsBytes();
      final ext = x.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
      await repo.uploadProductImage(p, bytes, ext);
      if (context.mounted) showSuccess(context, 'Фото загружено');
      await reload();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _editBalance(BuildContext context, Product p, Balance b) async {
    final minC = TextEditingController(text: Fmt.qty(b.minQuantity).replaceAll(' ', ''));
    final locC = TextEditingController(text: b.location ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(context.appRead.warehouseName(b.warehouseId)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: minC, keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: 'Минимальный остаток, ${Fmt.unitName(p.unit)}')),
          const SizedBox(height: 12),
          TextField(controller: locC, decoration: const InputDecoration(labelText: 'Место хранения (стеллаж-полка)')),
          const SizedBox(height: 8),
          Text('Количество меняется только складскими операциями.', style: Theme.of(c).textTheme.bodySmall),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Сохранить')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final min = Fmt.parseQty(minC.text);
    if (min == null || min < 0) {
      showError(context, Exception('VALIDATION: некорректный минимум'));
      return;
    }
    try {
      await context.repo.setBalanceSettings(p.id, b.warehouseId, min, locC.text);
      if (context.mounted) showSuccess(context, 'Сохранено');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }
}
