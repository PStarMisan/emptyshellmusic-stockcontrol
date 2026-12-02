import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../core/app_scope.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/ids.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/fx.dart';
import '../../widgets/geo.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';

class OrderData {
  final PurchaseOrder order;
  final List<PurchaseItem> items;
  const OrderData(this.order, this.items);
}

/// Заказ поставщику: позиции, статусы, приёмка (обновляет остатки и полученное количество)
class OrderPage extends StatelessWidget {
  const OrderPage({super.key, required this.orderId});
  final String orderId;

  Future<OrderData> _load(BuildContext context) async {
    final app = context.appRead;
    final o = await app.repo.purchaseOrder(orderId);
    if (o == null) throw Exception('NOT_FOUND: заказ не найден');
    // Кладовщик не видит цены: позиции приходят через RPC без закупочных цен
    final items = app.canSeeCosts ? o.items : await app.repo.receivableItems(orderId);
    return OrderData(o, items);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Заказ поставщику')),
      body: Loader<OrderData>(
        load: () => _load(context),
        reloadOn: const {'purchase_orders', 'stock_movements'},
        builder: (context, d, reload) => _body(context, d, reload),
      ),
    );
  }

  Widget _body(BuildContext context, OrderData d, Future<void> Function() reload) {
    final app = context.app;
    final o = d.order;
    final t = Theme.of(context).textTheme;
    final canManage = app.role == UserRole.manager || app.role == UserRole.buyer;
    final canReceive = (app.role == UserRole.manager || app.role == UserRole.storekeeper) && o.canReceive;
    return ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(o.number, style: t.headlineSmall),
                  const SizedBox(width: 10),
                  StatusChip(o.statusTitle, color: statusColor(o.status)),
                ]),
                const SizedBox(height: AppSpacing.md),
                InfoRow('Поставщик', o.supplierName),
                InfoRow('Склад', app.warehouseName(o.warehouseId)),
                InfoRow('Создан', Fmt.dateTime(o.createdAt)),
                InfoRow('Заказан', Fmt.dateTime(o.orderedAt)),
                InfoRow('Ожидаемая дата', Fmt.date(o.expectedDate)),
                if (o.closedAt != null) InfoRow('Закрыт', Fmt.dateTime(o.closedAt)),
                if (o.comment != null) InfoRow('Комментарий', o.comment),
                if (app.canSeeCosts) InfoRow('Сумма', Fmt.money(o.total)),
                if (o.carrier != null) InfoRow('Перевозчик', o.carrier),
                if (o.trackingNo != null)
                  InfoRow('Трек-номер', null,
                      valueWidget: SelectableText(o.trackingNo!,
                          style: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 1.2))),
              ]),
            ),
            ..._tracking(context, o),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(padding: const EdgeInsets.all(4), child: Text('Позиции (${d.items.length})', style: t.titleMedium)),
                for (final it in d.items)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: it.product == null
                        ? const Icon(Icons.inventory_2_outlined)
                        : ProductThumb(imagePath: it.product!.imagePath, categoryId: it.product!.categoryId, size: 40),
                    title: Text(it.name ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text('${it.sku ?? ''}${it.price != null ? ' · ${Fmt.money(it.price)} за ${Fmt.unitName(it.unit ?? 'pcs')}' : ''}'),
                    trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('${Fmt.qty(it.receivedQuantity)} / ${Fmt.qtyUnit(it.quantity, it.unit ?? 'pcs')}',
                          style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: it.remaining <= 0 ? AppColors.success : (it.receivedQuantity > 0 ? AppColors.warning : null))),
                      Text(it.remaining <= 0 ? 'получено' : 'осталось ${Fmt.qty(it.remaining)}', style: t.labelSmall),
                    ]),
                  ),
              ]),
            ),
            const SizedBox(height: AppSpacing.lg),
            Wrap(spacing: 12, runSpacing: 12, children: [
              if (canReceive)
                FilledButton.icon(
                  onPressed: () => _receive(context, d),
                  icon: const Icon(Icons.move_to_inbox_rounded),
                  label: const Text('Принять поставку'),
                ),
              if (canManage && o.status == 'draft')
                FilledButton.tonalIcon(
                  onPressed: () => _setStatus(context, o, 'ordered', 'Отправить заказ поставщику?'),
                  icon: const Icon(Icons.send_rounded),
                  label: const Text('Отправить поставщику'),
                ),
              if (canManage && (o.status == 'draft' || o.status == 'ordered' || o.status == 'partial'))
                OutlinedButton.icon(
                  onPressed: () => _setStatus(context, o, 'cancelled', 'Отменить заказ? Непоставленные позиции перестанут считаться ожидаемыми.'),
                  icon: const Icon(Icons.cancel_outlined, color: AppColors.danger),
                  label: const Text('Отменить'),
                ),
            ]),
          ]),
        ),
      ),
    ]);
  }

  /// Отслеживание поставки: карта маршрута поставщик → склад и грузовик в пути
  List<Widget> _tracking(BuildContext context, PurchaseOrder o) {
    if (!(o.inTransit || o.status == 'received')) return const [];
    final app = context.app;
    final s = o.supplier;
    final w = app.warehouses.where((x) => x.id == o.warehouseId).firstOrNull;
    final t = Theme.of(context).textTheme;
    final city = s?.city;
    return [
      const SizedBox(height: AppSpacing.md),
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Row(children: [
              Icon(o.status == 'received' ? Icons.verified_rounded : Icons.local_shipping_rounded,
                  color: o.status == 'received' ? AppColors.success : AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(o.status == 'received' ? 'Поставка доставлена' : 'Поставка в пути', style: t.titleMedium),
              ),
              if (o.inTransit) const LiveBadge(online: true),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: TruckProgress(progress: o.transitProgress, delivered: o.status == 'received', height: 44),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 2, 8, 10),
            child: Row(children: [
              Expanded(child: Text('${s?.name ?? o.supplierName ?? ''}${city != null ? ' · $city' : ''}', style: t.labelSmall)),
              Text(w?.name ?? '', style: t.labelSmall),
            ]),
          ),
          if (s != null && s.lat != null && s.lng != null && w != null && w.hasGeo)
            WarehouseMap(
              warehouses: [w],
              highlightId: w.id,
              height: 280,
              routes: [
                DeliveryRoute(
                  from: LatLng(s.lat!, s.lng!),
                  to: LatLng(w.lat!, w.lng!),
                  progress: o.status == 'received' ? 1 : o.transitProgress,
                  label: '${o.number} · ${s.name}',
                ),
              ],
            ),
        ]),
      ),
    ];
  }

  Future<void> _setStatus(BuildContext context, PurchaseOrder o, String status, String msg) async {
    final ok = await confirmAction(context,
        title: PurchaseOrder.statusTitles[status]!, message: msg, danger: status == 'cancelled');
    if (!ok || !context.mounted) return;
    try {
      await context.repo.setPurchaseStatus(o.id, status);
      if (context.mounted) showSuccess(context, 'Статус: ${PurchaseOrder.statusTitles[status]}');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _receive(BuildContext context, OrderData d) async {
    final done = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _ReceiveSheet(order: d.order, items: d.items.where((i) => i.remaining > 0).toList()),
    );
    if (done == true && context.mounted) {
      celebrate(context, icon: Icons.inventory_rounded);
      showSuccess(context, 'Поставка принята, остатки обновлены');
    }
  }
}

class _ReceiveSheet extends StatefulWidget {
  const _ReceiveSheet({required this.order, required this.items});
  final PurchaseOrder order;
  final List<PurchaseItem> items;
  @override
  State<_ReceiveSheet> createState() => _ReceiveSheetState();
}

class _ReceiveSheetState extends State<_ReceiveSheet> {
  late final Map<String, TextEditingController> _qty = {
    for (final i in widget.items) i.id: TextEditingController(text: Fmt.qty(i.remaining).replaceAll(' ', '')),
  };
  final _operationId = Ids.uuidV4(); // один на приёмку — повтор безопасен
  String? _attachment;
  bool _busy = false;
  bool _unknown = false;

  @override
  void dispose() {
    for (final c in _qty.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _attach() async {
    final repo = context.repo;
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 80);
      if (x == null) return;
      setState(() => _busy = true);
      final path = await repo.uploadAttachment(await x.readAsBytes(), x.name);
      if (mounted) setState(() => _attachment = path);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit() async {
    final q = <String, double>{};
    for (final i in widget.items) {
      final v = Fmt.parseQty(_qty[i.id]!.text) ?? 0;
      if (v < 0 || v > i.remaining) {
        showError(context, Exception('VALIDATION: ${i.name}: можно принять от 0 до ${Fmt.qty(i.remaining)}'));
        return;
      }
      if (Fmt.isDiscrete(i.unit ?? 'pcs') && v != v.roundToDouble()) {
        showError(context, Exception('VALIDATION: ${i.name}: только целое количество'));
        return;
      }
      q[i.id] = v;
    }
    if (q.values.every((v) => v == 0)) {
      showError(context, Exception('VALIDATION: укажите количество хотя бы по одной позиции'));
      return;
    }
    setState(() => _busy = true);
    try {
      await context.repo.receivePurchase(
          operationId: _operationId, orderId: widget.order.id, quantities: q, attachmentPath: _attachment);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      final err = AppError.from(e);
      if (err.isNetwork) setState(() => _unknown = true);
      showError(context, err);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Приёмка ${widget.order.number}', style: t.titleLarge),
        Text('Укажите фактически полученное количество', style: t.bodySmall),
        const SizedBox(height: AppSpacing.md),
        Flexible(
          child: ListView(shrinkWrap: true, children: [
            for (final i in widget.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i.name ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                      Text('осталось принять ${Fmt.qtyUnit(i.remaining, i.unit ?? 'pcs')}', style: t.labelSmall),
                    ]),
                  ),
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _qty[i.id],
                      textAlign: TextAlign.end,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(isDense: true, suffixText: Fmt.unitName(i.unit ?? 'pcs')),
                    ),
                  ),
                ]),
              ),
          ]),
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          onPressed: _busy ? null : _attach,
          icon: Icon(_attachment == null ? Icons.receipt_long_outlined : Icons.check_circle, color: _attachment == null ? null : AppColors.success),
          label: Text(_attachment == null ? 'Прикрепить фото накладной' : 'Накладная прикреплена'),
        ),
        if (_unknown)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Связь прервалась — результат неизвестен. Нажмите «Принять» ещё раз: повтор с тем же operation_id не задвоит приход.',
                style: t.bodySmall?.copyWith(color: AppColors.warning)),
          ),
        const SizedBox(height: AppSpacing.md),
        FilledButton.icon(
          onPressed: _busy ? null : _submit,
          icon: _busy
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.done_all_rounded),
          label: Text(_unknown ? 'Проверить и принять' : 'Принять'),
        ),
      ]),
    );
  }
}
