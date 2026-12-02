import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';
import 'inventory_session_page.dart';

/// Инвентаризации: кладовщик создаёт сессию и пересчитывает, руководитель подтверждает
class InventoryListPage extends StatelessWidget {
  const InventoryListPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final canCreate = app.role == UserRole.storekeeper || app.role == UserRole.manager;
    return Scaffold(
      appBar: AppBar(title: const Text('Инвентаризация')),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () => _create(context),
              icon: const Icon(Icons.playlist_add_check_rounded),
              label: const Text('Новая'),
            )
          : null,
      body: Loader<List<InventorySession>>(
        load: () => context.repo.inventories(),
        reloadOn: const {'inventory_sessions', 'inventory_items'},
        isEmpty: (l) => l.isEmpty,
        empty: const EmptyState(illustration: Illustration.box, title: 'Инвентаризаций ещё не было'),
        builder: (context, list, _) => ListView.separated(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 96),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, i) {
            final s = list[i];
            final t = Theme.of(context).textTheme;
            return FadeIn(
              index: i,
              child: AppCard(
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute<void>(builder: (_) => InventorySessionPage(sessionId: s.id))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(s.number, style: t.titleMedium),
                    const SizedBox(width: 8),
                    StatusChip(s.statusTitle, color: statusColor(s.status)),
                    const Spacer(),
                    Text(Fmt.relative(s.createdAt), style: t.labelSmall),
                  ]),
                  const SizedBox(height: 4),
                  Text('${app.warehouseName(s.warehouseId)} · ${s.createdByName ?? ''}', style: t.bodyMedium),
                  const SizedBox(height: 6),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    StatusChip('Позиций ${s.itemCount}', color: AppColors.secondary),
                    StatusChip('Посчитано ${s.counted}', color: AppColors.info),
                    if (s.surplus > 0) StatusChip('Излишки ${s.surplus}', color: AppColors.success),
                    if (s.shortage > 0) StatusChip('Недостачи ${s.shortage}', color: AppColors.danger),
                  ]),
                  if (s.status == 'draft' && s.itemCount > 0) ...[
                    const SizedBox(height: 8),
                    LinearProgressIndicator(value: s.counted / s.itemCount, minHeight: 4),
                  ],
                ]),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _create(BuildContext context) async {
    final app = context.appRead;
    final whs = app.myWarehouses;
    String? wh = app.selectedWarehouseId ?? (whs.isEmpty ? null : whs.first.id);
    var onlyLow = false;
    final comment = TextEditingController(text: 'Плановая инвентаризация');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Новая инвентаризация'),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                initialValue: wh,
                decoration: const InputDecoration(labelText: 'Склад'),
                items: [for (final w in whs) DropdownMenuItem(value: w.id, child: Text(w.name))],
                onChanged: (v) => set(() => wh = v),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: onlyLow,
                onChanged: (v) => set(() => onlyLow = v),
                title: const Text('Только позиции с дефицитом/нулём'),
                subtitle: const Text('Иначе — все позиции склада'),
              ),
              TextField(controller: comment, decoration: const InputDecoration(labelText: 'Комментарий')),
              const SizedBox(height: 8),
              Text('Если во время пересчёта по позиции пройдёт движение, система потребует её пересчитать.',
                  style: Theme.of(c).textTheme.bodySmall),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
            FilledButton(onPressed: wh == null ? null : () => Navigator.pop(c, true), child: const Text('Создать')),
          ],
        ),
      ),
    );
    if (ok != true || wh == null || !context.mounted) return;
    try {
      List<String>? ids;
      if (onlyLow) {
        final products = await app.repo.products();
        ids = [
          for (final p in products)
            for (final b in p.balances)
              if (b.warehouseId == wh && (b.isLow || b.isOut)) p.id,
        ];
      }
      final id = await app.repo.createInventory(wh!, ids, comment.text.trim());
      if (context.mounted) {
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => InventorySessionPage(sessionId: id)));
      }
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }
}
