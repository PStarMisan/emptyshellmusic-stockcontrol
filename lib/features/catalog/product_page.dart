import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/barcode.dart';
import '../../widgets/gallery.dart';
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
          final specs = _specs(context, d.product);
          final stock = _stock(context, d.product);
          final history = _history(context, d);
          return ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: [
            if (wide)
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: FadeIn(index: 0, child: info)),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Column(children: [
                    FadeIn(index: 1, child: specs),
                    const SizedBox(height: AppSpacing.lg),
                    FadeIn(index: 2, child: stock),
                    const SizedBox(height: AppSpacing.lg),
                    FadeIn(index: 3, child: history),
                  ]),
                ),
              ])
            else ...[
              FadeIn(index: 0, child: info),
              const SizedBox(height: AppSpacing.lg),
              FadeIn(index: 1, child: specs),
              const SizedBox(height: AppSpacing.lg),
              FadeIn(index: 2, child: stock),
              const SizedBox(height: AppSpacing.lg),
              FadeIn(index: 3, child: history),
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
        Stack(children: [
          ProductGallery(
            paths: p.galleryPaths,
            captions: [for (final i in p.images) i.caption],
            heroTag: 'product-${p.id}',
            categoryId: p.categoryId,
          ),
          if (app.canEditCatalog)
            Positioned(
              right: 14,
              top: 10,
              child: IconButton.filledTonal(
                tooltip: 'Загрузить фото',
                icon: const Icon(Icons.photo_camera_outlined),
                onPressed: () => _uploadPhoto(context, p, reload),
              ),
            ),
        ]),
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
          if (p.isDigital) const StatusChip('Виртуальная покупка', color: AppColors.primary, icon: Icons.cloud_download_outlined),
        ]),
        const SizedBox(height: AppSpacing.md),
        if (p.description != null) Text(p.description!, style: t.bodyMedium),
        const Divider(height: 32),
        InfoRow('Артикул', p.sku),
        InfoRow('Штрихкод', null,
            valueWidget: Align(alignment: Alignment.centerLeft, child: BarcodeView(p.barcode, height: 46))),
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

  /// Характеристики: вес, габариты, страна, гарантия + характеристики категории
  Widget _specs(BuildContext context, Product p) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final quick = <(IconData, String, String)>[
      if (p.weightKg != null) (Icons.scale_rounded, 'Вес', '${Fmt.qty(p.weightKg!)} кг'),
      if (p.dimensions != null && p.dimensions != '—') (Icons.straighten_rounded, 'Габариты, см', p.dimensions!),
      if (p.country != null && p.country != '—') (Icons.public_rounded, 'Производство', p.country!),
      (Icons.verified_user_rounded, 'Гарантия', (p.warrantyMonths ?? 0) == 0 ? 'нет' : '${p.warrantyMonths} мес.'),
    ];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.tune_rounded, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(child: Text('Характеристики', style: t.titleMedium)),
        ]),
        const SizedBox(height: AppSpacing.md),
        LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth > 520 ? 4 : 2;
          final w = (c.maxWidth - (cols - 1) * 8) / cols;
          return Wrap(spacing: 8, runSpacing: 8, children: [
            for (final (icon, label, value) in quick)
              SizedBox(
                width: w,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    gradient: LinearGradient(colors: [
                      AppColors.primary.withValues(alpha: 0.14),
                      AppColors.secondary.withValues(alpha: 0.06),
                    ]),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(icon, size: 18, color: scheme.primary),
                    const SizedBox(height: 6),
                    Text(value, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
                    Text(label, style: t.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ]),
                ),
              ),
          ]);
        }),
        if (p.specs.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          for (var i = 0; i < p.specs.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: i.isEven ? scheme.onSurface.withValues(alpha: 0.035) : null,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 5, child: Text(p.specs[i].key, style: TextStyle(color: scheme.onSurfaceVariant))),
                const SizedBox(width: 8),
                Expanded(flex: 6, child: Text(p.specs[i].value, style: const TextStyle(fontWeight: FontWeight.w600))),
              ]),
            ),
        ] else
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Text('Характеристики пока не заполнены', style: t.bodySmall),
          ),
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
        for (final b in p.balances) ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.warehouse_rounded, color: b.isOut ? AppColors.danger : (b.isLow ? AppColors.warning : AppColors.success)),
            title: Text(app.warehouseName(b.warehouseId)),
            subtitle: Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.shelves, size: 12),
                  const SizedBox(width: 4),
                  Text(b.location ?? 'без места', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                ]),
              ),
              const SizedBox(width: 6),
              Flexible(child: Text('мин. ${Fmt.qty(b.minQuantity)}', overflow: TextOverflow.ellipsis)),
            ]),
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
          _FillBar(quantity: b.quantity, min: b.minQuantity),
        ],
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


/// Полоска заполненности: остаток относительно двойного минимума (анимируется при изменении)
class _FillBar extends StatelessWidget {
  const _FillBar({required this.quantity, required this.min});
  final double quantity, min;
  @override
  Widget build(BuildContext context) {
    final cap = (min <= 0 ? 10 : min * 2).toDouble();
    final v = (quantity / cap).clamp(0.0, 1.0);
    final color = quantity <= 0 ? AppColors.danger : (quantity < min ? AppColors.warning : AppColors.success);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: v),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, x, _) => ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: x,
            minHeight: 5,
            color: color,
            backgroundColor: color.withValues(alpha: 0.12),
          ),
        ),
      ),
    );
  }
}
