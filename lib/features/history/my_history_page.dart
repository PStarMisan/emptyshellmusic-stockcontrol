import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/movement_tile.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';

/// История получения товаров сотрудником (RLS: только свои выдачи и возвраты)
class MyHistoryPage extends StatelessWidget {
  const MyHistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return Scaffold(
      appBar: AppBar(title: const Text('Моя история получения')),
      body: Loader<List<Movement>>(
        load: () => context.repo.movements(recipientId: app.profile?.id, limit: 200),
        reloadOn: const {'stock_movements'},
        isEmpty: (l) => l.isEmpty,
        empty: const EmptyState(
          illustration: Illustration.vinyl,
          title: 'Вы ещё ничего не получали',
          message: 'Здесь появятся товары, выданные вам по заявкам',
        ),
        builder: (context, list, _) {
          final issued = list.where((m) => m.type == MovementType.issue).length;
          final returned = list.where((m) => m.type == MovementType.ret).length;
          return ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: [
            Row(children: [
              Expanded(
                child: KpiCard(
                  title: 'Получено (операций)',
                  value: '$issued',
                  icon: Icons.outbox_rounded,
                  color: AppColors.secondary,
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: KpiCard(
                  title: 'Возвращено',
                  value: '$returned',
                  icon: Icons.assignment_return_rounded,
                  color: AppColors.info,
                ),
              ),
            ]),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 4),
              child: Column(children: [
                for (var i = 0; i < list.length; i++) FadeIn(index: i, child: MovementTile(list[i])),
              ]),
            ),
            const SizedBox(height: AppSpacing.md),
            Text('Последнее получение: ${Fmt.relative(list.first.createdAt)}', style: Theme.of(context).textTheme.bodySmall),
          ]);
        },
      ),
    );
  }
}
