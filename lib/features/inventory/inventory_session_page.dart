import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/fx.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';

/// Сессия инвентаризации: учётный остаток, факт, разница; отправка и подтверждение
class InventorySessionPage extends StatefulWidget {
  const InventorySessionPage({super.key, required this.sessionId});
  final String sessionId;
  @override
  State<InventorySessionPage> createState() => _InventorySessionPageState();
}

class _InventorySessionPageState extends State<InventorySessionPage> {
  String _filter = 'all';
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Инвентаризация')),
      body: Loader<InventorySession>(
        load: () async {
          final s = await context.repo.inventory(widget.sessionId);
          if (s == null) throw Exception('NOT_FOUND: сессия не найдена');
          return s;
        },
        reloadOn: const {'inventory_sessions', 'inventory_items'},
        builder: (context, s, reload) => _body(context, s, reload),
      ),
    );
  }

  Widget _body(BuildContext context, InventorySession s, Future<void> Function() reload) {
    final app = context.app;
    final t = Theme.of(context).textTheme;
    final editable = s.status == 'draft' && (app.role == UserRole.storekeeper || app.role == UserRole.manager);
    final items = s.items.where((i) => switch (_filter) {
          'todo' => i.actualQty == null,
          'diff' => i.actualQty != null && i.difference != 0,
          _ => true,
        }).toList();
    final plus = s.items.where((i) => i.difference > 0).fold<double>(0, (a, i) => a + i.difference);
    final minus = s.items.where((i) => i.difference < 0).fold<double>(0, (a, i) => a + i.difference);
    return ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(s.number, style: t.headlineSmall),
                  const SizedBox(width: 10),
                  StatusChip(s.statusTitle, color: statusColor(s.status)),
                ]),
                const SizedBox(height: 8),
                Text('${app.warehouseName(s.warehouseId)} · создал ${s.createdByName ?? ''} ${Fmt.relative(s.createdAt)}'),
                if (s.comment != null) Text(s.comment!, style: t.bodySmall),
                const SizedBox(height: AppSpacing.md),
                Wrap(spacing: 8, runSpacing: 6, children: [
                  StatusChip('Посчитано ${s.counted} из ${s.itemCount}', color: AppColors.info),
                  StatusChip('Излишки +${Fmt.qty(plus)}', color: AppColors.success),
                  StatusChip('Недостачи ${Fmt.qty(minus)}', color: AppColors.danger),
                ]),
                if (s.status == 'draft') ...[
                  const SizedBox(height: AppSpacing.md),
                  LinearProgressIndicator(value: s.itemCount == 0 ? 0 : s.counted / s.itemCount, minHeight: 6),
                ],
              ]),
            ),
            const SizedBox(height: AppSpacing.md),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'all', label: Text('Все')),
                ButtonSegment(value: 'todo', label: Text('Не посчитаны')),
                ButtonSegment(value: 'diff', label: Text('Расхождения')),
              ],
              selected: {_filter},
              onSelectionChanged: (v) => setState(() => _filter = v.first),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
              child: Column(children: [
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    const Expanded(child: Text('Товар', style: TextStyle(fontWeight: FontWeight.w600))),
                    const SizedBox(width: 70, child: Text('По базе', textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w600))),
                    SizedBox(width: editable ? 110 : 70, child: const Text('Факт', textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w600))),
                    const SizedBox(width: 70, child: Text('Разница', textAlign: TextAlign.end, style: TextStyle(fontWeight: FontWeight.w600))),
                  ]),
                ),
                const Divider(),
                if (items.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Нет позиций')),
                for (final i in items) _ItemRow(key: ValueKey(i.id), item: i, editable: editable, onSaved: reload),
              ]),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (editable)
              FilledButton.icon(
                onPressed: _busy || s.counted < s.itemCount ? null : () => _submit(context, s),
                icon: const Icon(Icons.send_rounded),
                label: Text(s.counted < s.itemCount ? 'Посчитайте все позиции (${s.itemCount - s.counted})' : 'Отправить на подтверждение'),
              ),
            if (s.status == 'submitted' && app.role == UserRole.manager)
              FilledButton.icon(
                onPressed: _busy ? null : () => _confirm(context, s),
                icon: const Icon(Icons.verified_rounded),
                label: const Text('Подтвердить и создать корректировки'),
              ),
            if (s.status == 'submitted' && app.role != UserRole.manager)
              const Text('Ожидает подтверждения руководителем', textAlign: TextAlign.center),
            if ((s.status == 'draft' || s.status == 'submitted') && (app.role == UserRole.storekeeper || app.role == UserRole.manager))
              TextButton(onPressed: _busy ? null : () => _cancel(context, s), child: const Text('Отменить инвентаризацию')),
          ]),
        ),
      ),
    ]);
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) {
        celebrate(context, icon: Icons.fact_check_rounded);
        showSuccess(context, success);
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _submit(BuildContext context, InventorySession s) async {
    final ok = await confirmAction(context,
        title: 'Отправить на подтверждение?',
        message: 'Руководитель проверит расхождения. Если остатки изменятся до подтверждения, потребуется пересчёт.');
    if (ok && context.mounted) {
      final repo = context.repo;
      await _run(() => repo.submitInventory(s.id), 'Отправлено руководителю');
    }
  }

  Future<void> _confirm(BuildContext context, InventorySession s) async {
    final diffs = s.items.where((i) => i.difference != 0).length;
    final ok = await confirmAction(context,
        title: 'Подтвердить ${s.number}?',
        message: 'Будет создано корректировок: $diffs. Повторное подтверждение не изменит остатки второй раз.');
    if (!ok || !context.mounted) return;
    final repo = context.repo;
    await _run(() async {
      final r = await repo.confirmInventory(s.id);
      if (r['already_confirmed'] == true) throw Exception('INVALID_STATUS: сессия уже подтверждена ранее');
    }, 'Подтверждено, остатки скорректированы');
  }

  Future<void> _cancel(BuildContext context, InventorySession s) async {
    final ok = await confirmAction(context, title: 'Отменить инвентаризацию?', message: 'Остатки не изменятся.', danger: true);
    if (ok && context.mounted) {
      final repo = context.repo;
      await _run(() => repo.cancelInventory(s.id), 'Инвентаризация отменена');
    }
  }
}

class _ItemRow extends StatefulWidget {
  const _ItemRow({super.key, required this.item, required this.editable, required this.onSaved});
  final InventoryItem item;
  final bool editable;
  final Future<void> Function() onSaved;
  @override
  State<_ItemRow> createState() => _ItemRowState();
}

class _ItemRowState extends State<_ItemRow> {
  late final _c = TextEditingController(text: widget.item.actualQty == null ? '' : Fmt.qty(widget.item.actualQty).replaceAll(' ', ''));
  bool _saving = false;

  @override
  void didUpdateWidget(covariant _ItemRow old) {
    super.didUpdateWidget(old);
    if (old.item.actualQty != widget.item.actualQty && !_saving) {
      _c.text = widget.item.actualQty == null ? '' : Fmt.qty(widget.item.actualQty).replaceAll(' ', '');
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final v = Fmt.parseQty(_c.text);
    if (v == null || v < 0) {
      showError(context, Exception('VALIDATION: введите фактическое количество ≥ 0'));
      return;
    }
    if (v == widget.item.actualQty) return;
    setState(() => _saving = true);
    try {
      await context.repo.saveCount(widget.item.id, v);
      await widget.onSaved();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _refresh() async {
    try {
      await context.repo.refreshInventoryItem(widget.item.id);
      await widget.onSaved();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.item;
    final unit = i.product?.unit ?? 'pcs';
    final d = i.actualQty == null ? null : i.difference;
    final color = d == null || d == 0 ? null : (d > 0 ? AppColors.success : AppColors.danger);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(
          child: Row(children: [
            ProductThumb(imagePath: i.product?.imagePath, categoryId: i.product?.categoryId, size: 36, radius: 8),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(i.product?.displayName ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${i.product?.sku ?? ''} · ${Fmt.unitName(unit)}', style: Theme.of(context).textTheme.labelSmall),
              ]),
            ),
            if (widget.editable)
              IconButton(
                tooltip: 'Пересчитать (обновить учётный остаток)',
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                onPressed: _refresh,
              ),
          ]),
        ),
        SizedBox(width: 70, child: Text(Fmt.qty(i.expectedQty), textAlign: TextAlign.end)),
        SizedBox(
          width: widget.editable ? 110 : 70,
          child: widget.editable
              ? Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Focus(
                    onFocusChange: (f) {
                      if (!f && _c.text.trim().isNotEmpty) _save();
                    },
                    child: TextField(
                      controller: _c,
                      textAlign: TextAlign.end,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      onSubmitted: (_) => _save(),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: '?',
                        suffixIcon: _saving
                            ? const Padding(padding: EdgeInsets.all(10), child: SizedBox.square(dimension: 12, child: CircularProgressIndicator(strokeWidth: 2)))
                            : null,
                      ),
                    ),
                  ),
                )
              : Text(i.actualQty == null ? '—' : Fmt.qty(i.actualQty), textAlign: TextAlign.end),
        ),
        SizedBox(
          width: 70,
          child: Text(
            d == null ? '' : (d > 0 ? '+${Fmt.qty(d)}' : Fmt.qty(d)),
            textAlign: TextAlign.end,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ),
      ]),
    );
  }
}
