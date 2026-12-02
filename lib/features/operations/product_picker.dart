import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';

/// Диалог выбора товара с поиском (ручной поиск вместо сканера)
Future<Product?> pickProduct(BuildContext context, {String? warehouseId}) {
  return showModalBottomSheet<Product>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 720),
    builder: (_) => FractionallySizedBox(heightFactor: 0.9, child: _ProductPicker(warehouseId: warehouseId)),
  );
}

class _ProductPicker extends StatefulWidget {
  const _ProductPicker({this.warehouseId});
  final String? warehouseId;
  @override
  State<_ProductPicker> createState() => _ProductPickerState();
}

class _ProductPickerState extends State<_ProductPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
        child: TextField(
          autofocus: true,
          onChanged: (v) => setState(() => _q = v.toLowerCase()),
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Поиск: название, артикул, штрихкод'),
        ),
      ),
      Expanded(
        child: Loader<List<Product>>(
          load: () => context.repo.products(),
          builder: (context, all, _) {
            final list = all.where((p) {
              if (_q.isEmpty) return true;
              return p.displayName.toLowerCase().contains(_q) || p.sku.toLowerCase().contains(_q) || p.barcode.contains(_q);
            }).toList();
            if (list.isEmpty) {
              return const EmptyState(title: 'Товар не найден', illustration: Illustration.search);
            }
            return ListView.builder(
              itemCount: list.length,
              itemBuilder: (_, i) {
                final p = list[i];
                final qty = widget.warehouseId == null
                    ? p.totalStock
                    : p.balances.where((b) => b.warehouseId == widget.warehouseId).fold(0.0, (s, b) => s + b.quantity);
                return ListTile(
                  leading: ProductThumb(imagePath: p.imagePath, categoryId: p.categoryId, size: 44),
                  title: Text(p.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text('${p.sku} · ${p.barcode}'),
                  trailing: Text(Fmt.qtyUnit(qty, p.unit),
                      style: TextStyle(fontWeight: FontWeight.w600, color: qty <= 0 ? AppColors.danger : null)),
                  onTap: () => Navigator.pop(context, p),
                );
              },
            );
          },
        ),
      ),
    ]);
  }
}
