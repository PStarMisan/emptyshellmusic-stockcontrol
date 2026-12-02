import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/movement_tile.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';
import 'operation_form_page.dart';

/// Журнал движений + запуск новых операций (кладовщик, руководитель)
class OperationsPage extends StatefulWidget {
  const OperationsPage({super.key, this.standalone = false});
  final bool standalone;
  @override
  State<OperationsPage> createState() => _OperationsPageState();
}

class _OperationsPageState extends State<OperationsPage> {
  MovementType? _type;
  String? _warehouseId;
  int _days = 30;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Операции и журнал'),
        actions: [
          WarehouseFilter(value: _warehouseId, onChanged: (v) => setState(() => _warehouseId = v)),
          const SizedBox(width: AppSpacing.md),
        ],
      ),
      floatingActionButton: app.canOperate
          ? FloatingActionButton.extended(
              onPressed: () => _newOp(context, MovementType.receipt),
              icon: const Icon(Icons.add),
              label: const Text('Операция'),
            )
          : null,
      body: Column(children: [
        if (app.canOperate) _quickActions(context),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: const Text('Все'), selected: _type == null, onSelected: (_) => setState(() => _type = null)),
              ),
              for (final t in MovementType.values)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    avatar: Icon(movementIcon(t), size: 16, color: movementColor(t)),
                    label: Text(t.title),
                    selected: _type == t,
                    onSelected: (_) => setState(() => _type = t),
                  ),
                ),
              const SizedBox(width: 12),
              DropdownButton<int>(
                value: _days,
                underline: const SizedBox.shrink(),
                items: const [
                  DropdownMenuItem(value: 1, child: Text('Сегодня')),
                  DropdownMenuItem(value: 7, child: Text('7 дней')),
                  DropdownMenuItem(value: 30, child: Text('30 дней')),
                  DropdownMenuItem(value: 60, child: Text('60 дней')),
                ],
                onChanged: (v) => setState(() => _days = v ?? 30),
              ),
            ],
          ),
        ),
        Expanded(
          child: Loader<List<Movement>>(
            deps: [_type, _warehouseId, _days],
            reloadOn: const {'stock_movements'},
            load: () {
              final now = DateTime.now();
              final from = DateTime(now.year, now.month, now.day).subtract(Duration(days: _days - 1));
              return context.repo.movements(type: _type?.code, warehouseId: _warehouseId, from: from, limit: 300);
            },
            isEmpty: (l) => l.isEmpty,
            empty: const EmptyState(
              illustration: Illustration.box,
              title: 'Операций не найдено',
              message: 'Измените фильтры или проведите первую операцию',
            ),
            builder: (context, list, _) {
              final groups = <String, List<Movement>>{};
              for (final m in list) {
                groups.putIfAbsent(Fmt.date(m.createdAt), () => []).add(m);
              }
              var i = 0;
              return ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, 96),
                children: [
                  Text('Найдено: ${list.length}${list.length >= 300 ? ' (показаны последние 300)' : ''}',
                      style: Theme.of(context).textTheme.bodySmall),
                  for (final e in groups.entries) ...[
                    SectionHeader(e.key, trailing: Text('${e.value.length}', style: Theme.of(context).textTheme.bodySmall)),
                    AppCard(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
                      child: Column(children: [
                        for (final m in e.value) FadeIn(index: i++, child: MovementTile(m)),
                      ]),
                    ),
                  ],
                ],
              );
            },
          ),
        ),
      ]),
    );
  }

  Widget _quickActions(BuildContext context) {
    final types = [MovementType.receipt, MovementType.issue, MovementType.writeoff, MovementType.ret, MovementType.transfer];
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.sm),
      child: LayoutBuilder(builder: (context, c) {
        final perRow = c.maxWidth > 700 ? 5 : 3;
        final w = (c.maxWidth - (perRow - 1) * 8) / perRow;
        return Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in types)
            SizedBox(
              width: w,
              child: Material(
                color: movementColor(t).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: () => _newOp(context, t),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(children: [
                      Icon(movementIcon(t), color: movementColor(t)),
                      const SizedBox(height: 4),
                      Text(t.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                    ]),
                  ),
                ),
              ),
            ),
        ]);
      }),
    );
  }

  void _newOp(BuildContext context, MovementType t) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => OperationFormPage(initialType: t)));
}
