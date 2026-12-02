import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/ui.dart';
import '../operations/product_picker.dart';

class _Line {
  final String productId, name, unit;
  final TextEditingController qty, price;
  _Line(this.productId, this.name, this.unit, double q, double? p)
      : qty = TextEditingController(text: Fmt.qty(q).replaceAll(' ', '')),
        price = TextEditingController(text: p == null ? '' : p.round().toString());
}

/// Новый заказ поставщику (снабженец, руководитель)
class OrderCreatePage extends StatefulWidget {
  const OrderCreatePage({super.key, this.prefill = const [], this.warehouseId});
  final List<Recommendation> prefill;
  final String? warehouseId;
  @override
  State<OrderCreatePage> createState() => _OrderCreatePageState();
}

class _OrderCreatePageState extends State<OrderCreatePage> {
  final _form = GlobalKey<FormState>();
  final _comment = TextEditingController();
  List<Supplier> _suppliers = const [];
  Map<String, double> _costs = const {};
  String? _supplierId;
  String? _warehouseId;
  DateTime _expected = DateTime.now().add(const Duration(days: 7));
  final List<_Line> _lines = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    for (final r in widget.prefill) {
      _lines.add(_Line(r.productId, r.name, r.unit, r.recommended, r.lastPrice));
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final app = context.appRead;
    setState(() => _warehouseId = widget.warehouseId ??
        app.myWarehouses.where((w) => w.code == 'MAIN').map((w) => w.id).firstOrNull ??
        app.myWarehouses.firstOrNull?.id);
    try {
      final r = await Future.wait([app.repo.suppliers(), app.repo.allCosts()]);
      if (!mounted) return;
      setState(() {
        _suppliers = (r[0] as List<Supplier>).where((s) => s.isActive).toList();
        _costs = r[1] as Map<String, double>;
      });
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  void dispose() {
    _comment.dispose();
    for (final l in _lines) {
      l.qty.dispose();
      l.price.dispose();
    }
    super.dispose();
  }

  double get _total => _lines.fold(0, (s, l) => s + (Fmt.parseQty(l.qty.text) ?? 0) * (Fmt.parseQty(l.price.text) ?? 0));

  Future<void> _add() async {
    final p = await pickProduct(context, warehouseId: _warehouseId);
    if (p == null) return;
    if (_lines.any((l) => l.productId == p.id)) {
      if (mounted) showError(context, Exception('VALIDATION: товар уже есть в заказе'));
      return;
    }
    setState(() => _lines.add(_Line(p.id, p.displayName, p.unit, p.minStock > 0 ? p.minStock : 1, _costs[p.id])));
  }

  Future<void> _save(bool submit) async {
    if (!_form.currentState!.validate()) return;
    if (_lines.isEmpty) {
      showError(context, Exception('VALIDATION: добавьте хотя бы одну позицию'));
      return;
    }
    if (submit) {
      final ok = await confirmAction(context,
          title: 'Отправить заказ поставщику?',
          message: 'Позиции станут ожидаемым поступлением и будут учитываться в рекомендациях.',
          details: InfoRow('Сумма', Fmt.money(_total)));
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      await context.repo.createPurchaseOrder(
        supplierId: _supplierId!,
        warehouseId: _warehouseId!,
        expectedDate: _expected,
        comment: _comment.text.trim().isEmpty ? null : _comment.text.trim(),
        submit: submit,
        items: [
          for (final l in _lines)
            {'product_id': l.productId, 'quantity': Fmt.parseQty(l.qty.text), 'price': Fmt.parseQty(l.price.text) ?? 0},
        ],
      );
      if (!mounted) return;
      showSuccess(context, submit ? 'Заказ отправлен поставщику' : 'Черновик сохранён');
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
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Новый заказ поставщику')),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    DropdownButtonFormField<String>(
                      key: ValueKey('sup-${_suppliers.length}'),
                      initialValue: _supplierId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Поставщик *'),
                      items: [
                        for (final s in _suppliers)
                          DropdownMenuItem(value: s.id, child: Text('${s.name} · срок ${s.leadTimeDays} дн.', overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (v) => setState(() {
                        _supplierId = v;
                        final s = _suppliers.where((s) => s.id == v).firstOrNull;
                        if (s != null) _expected = DateTime.now().add(Duration(days: s.leadTimeDays));
                      }),
                      validator: (v) => v == null ? 'Выберите поставщика' : null,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Row(children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey('wh-$_warehouseId'),
                          initialValue: _warehouseId,
                          decoration: const InputDecoration(labelText: 'Склад приёмки *'),
                          items: [for (final w in app.myWarehouses) DropdownMenuItem(value: w.id, child: Text(w.name))],
                          onChanged: (v) => setState(() => _warehouseId = v),
                          validator: (v) => v == null ? 'Выберите склад' : null,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: InkWell(
                          borderRadius: AppRadius.input,
                          onTap: () async {
                            final d = await showDatePicker(
                              context: context,
                              initialDate: _expected,
                              firstDate: DateTime.now().subtract(const Duration(days: 1)),
                              lastDate: DateTime.now().add(const Duration(days: 180)),
                            );
                            if (d != null) setState(() => _expected = d);
                          },
                          child: InputDecorator(
                            decoration: const InputDecoration(labelText: 'Ожидаемая дата', suffixIcon: Icon(Icons.event)),
                            child: Text(Fmt.date(_expected)),
                          ),
                        ),
                      ),
                    ]),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(controller: _comment, decoration: const InputDecoration(labelText: 'Комментарий')),
                  ]),
                ),
                const SizedBox(height: AppSpacing.md),
                AppCard(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text('Позиции (${_lines.length})', style: t.titleMedium)),
                      TextButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Добавить')),
                    ]),
                    if (_lines.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Добавьте товары в заказ')),
                    for (final l in _lines)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(children: [
                          Expanded(child: Text(l.name, maxLines: 2, overflow: TextOverflow.ellipsis)),
                          SizedBox(
                            width: 90,
                            child: TextFormField(
                              controller: l.qty,
                              onChanged: (_) => setState(() {}),
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              decoration: InputDecoration(isDense: true, suffixText: Fmt.unitName(l.unit), labelText: 'Кол-во'),
                              validator: (v) {
                                final q = Fmt.parseQty(v ?? '');
                                if (q == null || q <= 0) return '> 0';
                                if (Fmt.isDiscrete(l.unit) && q != q.roundToDouble()) return 'целое';
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 110,
                            child: TextFormField(
                              controller: l.price,
                              onChanged: (_) => setState(() {}),
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(isDense: true, suffixText: '₸', labelText: 'Цена'),
                              validator: (v) => (Fmt.parseQty(v ?? '') ?? -1) < 0 ? 'цена' : null,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => setState(() => _lines.remove(l)),
                          ),
                        ]),
                      ),
                    const Divider(),
                    Align(alignment: Alignment.centerRight, child: Text('Итого: ${Fmt.money(_total)}', style: t.titleMedium)),
                  ]),
                ),
                const SizedBox(height: AppSpacing.lg),
                Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.end, children: [
                  OutlinedButton(onPressed: _busy ? null : () => _save(false), child: const Text('Сохранить черновик')),
                  FilledButton.icon(
                    onPressed: _busy ? null : () => _save(true),
                    icon: const Icon(Icons.send_rounded),
                    label: const Text('Отправить поставщику'),
                  ),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
