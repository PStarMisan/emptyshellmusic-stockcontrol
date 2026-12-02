import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';
import '../scanner/scanner_page.dart';
import 'product_edit_page.dart';
import 'product_page.dart';

/// Каталог товаров с поиском и фильтрами (категория, склад, наличие)
class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key, this.initialLevel, this.standalone = false});
  final StockLevel? initialLevel;
  final bool standalone;
  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  final _search = TextEditingController();
  String _query = '';
  String? _categoryId;
  StockLevel? _level;
  String? _warehouseId;
  String _sort = 'name';

  @override
  void initState() {
    super.initState();
    _level = widget.initialLevel;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  double _qty(Product p) => _warehouseId == null
      ? p.totalStock
      : p.balances.where((b) => b.warehouseId == _warehouseId).fold(0.0, (s, b) => s + b.quantity);

  StockLevel _levelOf(Product p) {
    if (_warehouseId == null) return p.level;
    final bs = p.balances.where((b) => b.warehouseId == _warehouseId).toList();
    if (bs.isEmpty) return StockLevel.none;
    final b = bs.first;
    return b.isOut ? StockLevel.out : (b.isLow ? StockLevel.low : StockLevel.ok);
  }

  List<Product> _filter(List<Product> all) {
    final q = _query.trim().toLowerCase();
    final list = all.where((p) {
      if (_categoryId != null && p.categoryId != _categoryId) return false;
      final lvl = _levelOf(p);
      if (_warehouseId != null && lvl == StockLevel.none) return false;
      if (_level != null && lvl != _level) return false;
      if (q.isEmpty) return true;
      return p.name.toLowerCase().contains(q) ||
          (p.brand ?? '').toLowerCase().contains(q) ||
          p.sku.toLowerCase().contains(q) ||
          p.barcode.contains(q);
    }).toList();
    switch (_sort) {
      case 'stock_asc':
        list.sort((a, b) => _qty(a).compareTo(_qty(b)));
      case 'stock_desc':
        list.sort((a, b) => _qty(b).compareTo(_qty(a)));
      case 'price':
        list.sort((a, b) => b.salePrice.compareTo(a.salePrice));
      default:
        list.sort((a, b) => a.displayName.compareTo(b.displayName));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Каталог товаров'),
        actions: [
          IconButton(
            tooltip: 'Сканировать штрихкод',
            icon: const Icon(Icons.qr_code_scanner_rounded),
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => const ScannerPage(standalone: true))),
          ),
          PopupMenuButton<String>(
            tooltip: 'Сортировка',
            icon: const Icon(Icons.sort_rounded),
            initialValue: _sort,
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'name', child: Text('По названию')),
              PopupMenuItem(value: 'stock_asc', child: Text('Сначала мало на складе')),
              PopupMenuItem(value: 'stock_desc', child: Text('Сначала много на складе')),
              PopupMenuItem(value: 'price', child: Text('По цене')),
            ],
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: app.canEditCatalog
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(context)
                  .push(MaterialPageRoute<void>(builder: (_) => const ProductEditPage())),
              icon: const Icon(Icons.add),
              label: const Text('Товар'),
            )
          : null,
      body: Loader<List<Product>>(
        load: () => context.repo.products(),
        reloadOn: const {'stock_balances', 'products'},
        builder: (context, all, _) {
          final items = _filter(all);
          return CustomScrollView(slivers: [
            SliverToBoxAdapter(child: _filters(context, all.length, items.length)),
            if (items.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EmptyState(
                  illustration: Illustration.search,
                  title: 'Ничего не найдено',
                  message: 'Попробуйте изменить запрос или сбросить фильтры',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, 96),
                sliver: SliverLayoutBuilder(builder: (context, c) {
                  final cols = (c.crossAxisExtent / 420).floor().clamp(1, 4);
                  return SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      mainAxisExtent: 92,
                      crossAxisSpacing: AppSpacing.md,
                      mainAxisSpacing: AppSpacing.md,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => FadeIn(index: i, child: _tile(context, items[i])),
                      childCount: items.length,
                    ),
                  );
                }),
              ),
          ]);
        },
      ),
    );
  }

  Widget _filters(BuildContext context, int total, int shown) {
    final app = context.app;
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.md),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Название, бренд, артикул или штрихкод',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          _search.clear();
                          _query = '';
                        })),
              ),
            ),
          ),
          if (app.myWarehouses.length > 1) ...[
            const SizedBox(width: AppSpacing.sm),
            WarehouseFilter(value: _warehouseId, onChanged: (v) => setState(() => _warehouseId = v)),
          ],
        ]),
        const SizedBox(height: AppSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final l in [null, StockLevel.ok, StockLevel.low, StockLevel.out])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(l == null ? 'Все' : levelTitle(l)),
                  selected: _level == l,
                  avatar: l == null ? null : Icon(Icons.circle, size: 10, color: levelColor(l)),
                  onSelected: (_) => setState(() => _level = l),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FilterChip(
                label: const Text('Все категории'),
                selected: _categoryId == null,
                onSelected: (_) => setState(() => _categoryId = null),
              ),
            ),
            for (final c in app.categories)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  avatar: Icon(categoryIcon(c.icon), size: 16, color: AppColors.fromHex(c.color)),
                  label: Text(c.name),
                  selected: _categoryId == c.id,
                  onSelected: (s) => setState(() => _categoryId = s ? c.id : null),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        Text('Показано $shown из $total', style: Theme.of(context).textTheme.bodySmall),
      ]),
    );
  }

  Widget _tile(BuildContext context, Product p) {
    final lvl = _levelOf(p);
    final t = Theme.of(context).textTheme;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ProductPage(productId: p.id))),
      child: Row(children: [
        Hero(tag: 'product-${p.id}', child: ProductThumb(imagePath: p.imagePath, categoryId: p.categoryId, size: 60)),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(p.displayName, maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Row(children: [
              Flexible(
                child: Text('${p.sku} · ${Fmt.money(p.salePrice)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: t.bodySmall),
              ),
              if (p.isDigital) ...[
                const SizedBox(width: 6),
                const StatusChip('цифровой', color: AppColors.info),
              ],
            ]),
          ]),
        ),
        Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
          AnimatedQty(_qty(p), unit: p.unit, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          StatusChip(levelTitle(lvl), color: levelColor(lvl)),
        ]),
      ]),
    );
  }
}
