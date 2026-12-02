import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/ids.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/ui.dart';

/// Создание/редактирование товара (руководитель, снабженец)
class ProductEditPage extends StatefulWidget {
  const ProductEditPage({super.key, this.product, this.cost});
  final Product? product;
  final double? cost;
  @override
  State<ProductEditPage> createState() => _ProductEditPageState();
}

class _ProductEditPageState extends State<ProductEditPage> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.product?.name);
  late final _brand = TextEditingController(text: widget.product?.brand);
  late final _sku = TextEditingController(text: widget.product?.sku);
  late final _barcode = TextEditingController(text: widget.product?.barcode);
  late final _price = TextEditingController(text: widget.product == null ? '' : widget.product!.salePrice.round().toString());
  late final _cost = TextEditingController(text: widget.cost?.round().toString() ?? '');
  late final _min = TextEditingController(text: widget.product == null ? '1' : Fmt.qty(widget.product!.minStock).replaceAll(' ', ''));
  late final _safety = TextEditingController(text: widget.product == null ? '1' : Fmt.qty(widget.product!.safetyStock).replaceAll(' ', ''));
  late final _description = TextEditingController(text: widget.product?.description);
  late String? _categoryId = widget.product?.categoryId;
  late String _unit = widget.product?.unit ?? 'pcs';
  late String _consumption = widget.product?.consumption ?? 'medium';
  late bool _digital = widget.product?.isDigital ?? false;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _brand, _sku, _barcode, _price, _cost, _min, _safety, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _num(String? v, {bool required = true}) {
    if ((v ?? '').trim().isEmpty) return required ? 'Обязательное поле' : null;
    final n = Fmt.parseQty(v!);
    if (n == null || n < 0) return 'Введите неотрицательное число';
    return null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final repo = context.repo;
    try {
      final id = await repo.saveProduct(widget.product?.id, {
        'name': _name.text.trim(),
        'brand': _brand.text.trim().isEmpty ? null : _brand.text.trim(),
        'sku': _sku.text.trim().toUpperCase(),
        'barcode': _barcode.text.trim(),
        'category_id': _categoryId,
        'unit': _unit,
        'sale_price': Fmt.parseQty(_price.text),
        'min_stock': Fmt.parseQty(_min.text),
        'safety_stock': Fmt.parseQty(_safety.text),
        'consumption': _consumption,
        'is_digital': _digital,
        'description': _description.text.trim().isEmpty ? null : _description.text.trim(),
      });
      final cost = Fmt.parseQty(_cost.text);
      if (cost != null && cost != widget.cost) await repo.setProductCost(id, cost);
      if (!mounted) return;
      showSuccess(context, widget.product == null ? 'Товар создан' : 'Изменения сохранены');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: Text(widget.product == null ? 'Новый товар' : 'Редактирование')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  TextFormField(
                    controller: _name,
                    decoration: const InputDecoration(labelText: 'Название *'),
                    validator: (v) => (v ?? '').trim().length < 2 ? 'Укажите название' : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(controller: _brand, decoration: const InputDecoration(labelText: 'Бренд')),
                  const SizedBox(height: AppSpacing.md),
                  Row(children: [
                    Expanded(
                      child: TextFormField(
                        controller: _sku,
                        decoration: const InputDecoration(labelText: 'Артикул *', hintText: 'ESM-ACC-025'),
                        validator: (v) => (v ?? '').trim().length < 3 ? 'Минимум 3 символа' : null,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: TextFormField(
                        controller: _barcode,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Штрихкод EAN-13 *'),
                        validator: (v) => Ids.isValidEan((v ?? '').trim()) ? null : 'Неверный EAN (контрольная цифра)',
                      ),
                    ),
                  ]),
                  const SizedBox(height: AppSpacing.md),
                  DropdownButtonFormField<String>(
                    initialValue: _categoryId,
                    decoration: const InputDecoration(labelText: 'Категория *'),
                    items: [for (final c in app.categories) DropdownMenuItem(value: c.id, child: Text(c.name))],
                    onChanged: (v) => setState(() => _categoryId = v),
                    validator: (v) => v == null ? 'Выберите категорию' : null,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _unit,
                        decoration: const InputDecoration(labelText: 'Единица измерения'),
                        items: [
                          for (final e in Fmt.units.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
                        ],
                        onChanged: (v) => setState(() => _unit = v ?? 'pcs'),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _consumption,
                        decoration: const InputDecoration(labelText: 'Уровень расхода'),
                        items: const [
                          DropdownMenuItem(value: 'high', child: Text('Высокий')),
                          DropdownMenuItem(value: 'medium', child: Text('Средний')),
                          DropdownMenuItem(value: 'low', child: Text('Низкий')),
                        ],
                        onChanged: (v) => setState(() => _consumption = v ?? 'medium'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: AppSpacing.md),
                  Row(children: [
                    Expanded(
                      child: TextFormField(
                        controller: _price,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Цена продажи, ₸ *'),
                        validator: _num,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: TextFormField(
                        controller: _cost,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'Закупочная цена, ₸', suffixIcon: Icon(Icons.lock_outline_rounded, size: 18)),
                        validator: (v) => _num(v, required: false),
                      ),
                    ),
                  ]),
                  const SizedBox(height: AppSpacing.md),
                  Row(children: [
                    Expanded(
                      child: TextFormField(
                        controller: _min,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Минимальный остаток'),
                        validator: _num,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: TextFormField(
                        controller: _safety,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Страховой запас'),
                        validator: _num,
                      ),
                    ),
                  ]),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: _description,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Описание'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _digital,
                    onChanged: (v) => setState(() => _digital = v),
                    title: const Text('Виртуальный товар (лицензия / плагин)'),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.icon(
                    onPressed: _busy ? null : _save,
                    icon: _busy
                        ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.save_outlined),
                    label: const Text('Сохранить'),
                  ),
                  if (widget.product == null) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text('Фото можно загрузить в карточке товара после сохранения. '
                        'Остатки появляются после первой приёмки.',
                        style: Theme.of(context).textTheme.bodySmall),
                  ],
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
