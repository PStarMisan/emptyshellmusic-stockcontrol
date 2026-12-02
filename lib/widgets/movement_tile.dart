import 'package:flutter/material.dart';

import '../core/app_scope.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import 'ui.dart';

/// Строка журнала движений
class MovementTile extends StatelessWidget {
  const MovementTile(this.m, {super.key, this.showProduct = true, this.onTap});
  final Movement m;
  final bool showProduct;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final color = movementColor(m.type);
    final t = Theme.of(context).textTheme;
    final unit = m.product?.unit ?? 'pcs';
    final wh = m.type == MovementType.transfer
        ? '${app.warehouseName(m.warehouseId)} → ${app.warehouseName(m.toWarehouseId)}'
        : app.warehouseName(m.warehouseId);
    final details = <String>[
      wh,
      if (m.recipientName != null && m.type == MovementType.issue) m.recipientName!,
      if (m.reason != null && m.type != MovementType.receipt) m.reason!,
    ];
    return InkWell(
      onTap: onTap ?? () => showMovementSheet(context, m),
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(12)),
            child: Icon(movementIcon(m.type), color: color, size: 20),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                showProduct ? (m.product?.displayName ?? 'Товар') : m.type.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                '${showProduct ? '${m.type.title} · ' : ''}${details.join(' · ')}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ]),
          ),
          const SizedBox(width: AppSpacing.sm),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(
              '${m.type == MovementType.transfer ? '⇄ ' : (m.sign > 0 ? '+' : '−')}${Fmt.qtyUnit(m.quantity, unit)}',
              style: t.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: m.type == MovementType.transfer ? color : (m.sign > 0 ? AppColors.success : AppColors.danger),
              ),
            ),
            Text(Fmt.relative(m.createdAt), style: t.labelSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        ]),
      ),
    );
  }
}

/// Детали движения (только просмотр: проведённые записи не редактируются)
void showMovementSheet(BuildContext context, Movement m) {
  final app = context.appRead;
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.xl, 0, AppSpacing.xl, AppSpacing.xl),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(movementIcon(m.type), color: movementColor(m.type)),
            const SizedBox(width: 8),
            Text('${m.type.title} №${m.id}', style: Theme.of(c).textTheme.titleLarge),
            const Spacer(),
            const StatusChip('Проведено', color: AppColors.success, icon: Icons.lock_outline_rounded),
          ]),
          const SizedBox(height: AppSpacing.md),
          InfoRow('Товар', m.product?.displayName),
          InfoRow('Количество', Fmt.qtyUnit(m.quantity, m.product?.unit ?? 'pcs')),
          InfoRow(m.type == MovementType.transfer ? 'Откуда' : 'Склад', app.warehouseName(m.warehouseId)),
          if (m.toWarehouseId != null) InfoRow('Куда', app.warehouseName(m.toWarehouseId)),
          if (m.balanceAfter != null) InfoRow('Остаток после', Fmt.qty(m.balanceAfter)),
          if (m.recipientName != null) InfoRow('Получатель', m.recipientName),
          if (m.reason != null) InfoRow('Основание', m.reason),
          if (m.comment != null) InfoRow('Комментарий', m.comment),
          if (m.returnOf != null) InfoRow('Возврат по выдаче', '№${m.returnOf}'),
          InfoRow('Автор', m.authorName),
          InfoRow('Время', Fmt.dateTime(m.createdAt)),
          InfoRow('operation_id', m.operationId),
          if (m.attachmentPath != null)
            InfoRow('Вложение', null,
                valueWidget: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(padding: EdgeInsets.zero),
                    icon: const Icon(Icons.attach_file_rounded, size: 18),
                    label: Text(m.attachmentPath!.split('/').last),
                    onPressed: () => showAttachment(c, m.attachmentPath!),
                  ),
                )),
          const SizedBox(height: AppSpacing.sm),
          Text('Проведённые операции нельзя изменить или удалить. Ошибка исправляется новой операцией.',
              style: Theme.of(c).textTheme.bodySmall),
        ]),
      ),
    ),
  );
}

Future<void> showAttachment(BuildContext context, String path) async {
  final repo = context.repo;
  try {
    final url = await repo.attachmentUrl(path);
    if (!context.mounted) return;
    final isImage = RegExp(r'\.(png|jpe?g|webp)$', caseSensitive: false).hasMatch(path);
    await showDialog<void>(
      context: context,
      builder: (c) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640, maxHeight: 640),
          child: isImage
              ? InteractiveViewer(
                  child: Image.network(url,
                      errorBuilder: (_, _, _) => const Padding(
                          padding: EdgeInsets.all(24), child: Text('Файл недоступен в хранилище'))))
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: SelectableText('Документ: $path\n\nСсылка (1 час):\n$url'),
                ),
        ),
      ),
    );
  } catch (e) {
    if (context.mounted) showError(context, e);
  }
}
