import 'package:flutter/material.dart';

import '../core/app_scope.dart';
import '../core/errors.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import 'fx.dart';

IconData categoryIcon(String? icon) => switch (icon) {
      'guitar' => Icons.music_note_rounded,
      'piano' => Icons.piano_rounded,
      'drum' => Icons.album_outlined,
      'speaker' => Icons.speaker_rounded,
      'headphones' => Icons.headphones_rounded,
      'cable' => Icons.cable_rounded,
      'album' => Icons.album_rounded,
      'violin' => Icons.queue_music_rounded,
      'plugin' => Icons.extension_rounded,
      _ => Icons.music_note_rounded,
    };

IconData movementIcon(MovementType t) => switch (t) {
      MovementType.receipt => Icons.move_to_inbox_rounded,
      MovementType.issue => Icons.outbox_rounded,
      MovementType.writeoff => Icons.delete_sweep_rounded,
      MovementType.ret => Icons.assignment_return_rounded,
      MovementType.transfer => Icons.swap_horiz_rounded,
      MovementType.adjustment => Icons.tune_rounded,
    };

Color movementColor(MovementType t) => switch (t) {
      MovementType.receipt => AppColors.success,
      MovementType.issue => AppColors.secondary,
      MovementType.writeoff => AppColors.danger,
      MovementType.ret => AppColors.info,
      MovementType.transfer => AppColors.primary,
      MovementType.adjustment => AppColors.warning,
    };

Color levelColor(StockLevel l) => switch (l) {
      StockLevel.ok => AppColors.success,
      StockLevel.low => AppColors.warning,
      StockLevel.out => AppColors.danger,
      StockLevel.none => AppColors.graphite400,
    };

String levelTitle(StockLevel l) => switch (l) {
      StockLevel.ok => 'В наличии',
      StockLevel.low => 'Мало',
      StockLevel.out => 'Нет в наличии',
      StockLevel.none => 'Не хранится',
    };

Color statusColor(String status) => switch (status) {
      'new' || 'draft' => AppColors.info,
      'approved' || 'ordered' || 'submitted' => AppColors.secondary,
      'partial' => AppColors.warning,
      'issued' || 'received' || 'confirmed' => AppColors.success,
      'rejected' || 'cancelled' => AppColors.danger,
      _ => AppColors.graphite400,
    };

class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {super.key, required this.color, this.icon});
  final String label;
  final Color color;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 13, color: color), const SizedBox(width: 4)],
          Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
        ]),
      );
}

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(AppSpacing.lg), this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final card = Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
    );
    // кликабельные карточки чуть «приподнимаются» при наведении мыши
    return onTap == null ? card : HoverLift(child: card);
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing, this.padding});
  final String title;
  final Widget? trailing;
  final EdgeInsets? padding;
  @override
  Widget build(BuildContext context) => Padding(
        padding: padding ?? const EdgeInsets.fromLTRB(AppSpacing.xs, AppSpacing.lg, AppSpacing.xs, AppSpacing.sm),
        child: Row(children: [
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
          ?trailing,
        ]),
      );
}

/// Плавное появление элементов списка (каскадом)
class FadeIn extends StatelessWidget {
  const FadeIn({super.key, required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final ms = 260 + (index.clamp(0, 12) * 45);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: ms),
      curve: Curves.easeOutCubic,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 14), child: c),
      ),
      child: child,
    );
  }
}

/// Количество с анимацией изменения (подсветка при обновлении через Realtime)
class AnimatedQty extends StatefulWidget {
  const AnimatedQty(this.value, {super.key, this.unit, this.style, this.color});
  final double value;
  final String? unit;
  final TextStyle? style;
  final Color? color;
  @override
  State<AnimatedQty> createState() => _AnimatedQtyState();
}

class _AnimatedQtyState extends State<AnimatedQty> with SingleTickerProviderStateMixin {
  late double _from = widget.value;
  late final AnimationController _flash = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  Color _flashColor = AppColors.success;

  @override
  void didUpdateWidget(covariant AnimatedQty old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value) {
      _from = old.value;
      _flashColor = widget.value > old.value ? AppColors.success : AppColors.danger;
      _flash.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = (widget.style ?? Theme.of(context).textTheme.titleMedium)?.copyWith(color: widget.color);
    return AnimatedBuilder(
      animation: _flash,
      builder: (_, _) {
        final glow = (1 - _flash.value) * (_flash.isAnimating ? 1 : 0);
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: _flashColor.withValues(alpha: 0.22 * glow),
            borderRadius: BorderRadius.circular(6),
          ),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: _from, end: widget.value),
            duration: const Duration(milliseconds: 600),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) {
              final shown = Fmt.isDiscrete(widget.unit ?? 'pcs') ? v.roundToDouble() : (v * 10).round() / 10;
              return Text(
                widget.unit == null ? Fmt.qty(shown) : Fmt.qtyUnit(shown, widget.unit!),
                style: style,
              );
            },
          ),
        );
      },
    );
  }
}

/// Миниатюра товара: фото из Storage или иконка категории
class ProductThumb extends StatelessWidget {
  const ProductThumb({super.key, this.imagePath, this.categoryId, this.size = 52, this.radius = 12});
  final String? imagePath;
  final String? categoryId;
  final double size, radius;

  @override
  Widget build(BuildContext context) {
    final app = context.appRead;
    final cat = app.category(categoryId);
    final color = AppColors.fromHex(cat?.color);
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [color.withValues(alpha: 0.85), color.withValues(alpha: 0.45)],
            begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(categoryIcon(cat?.icon), color: Colors.white, size: size * 0.5),
    );
    if (imagePath == null || imagePath!.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        app.repo.productImageUrl(imagePath!),
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
        loadingBuilder: (c, child, progress) => progress == null
            ? child
            : SizedBox(width: size, height: size, child: Center(child: EqualizerLoader(size: (size * 0.4).clamp(12.0, 28.0)))),
      ),
    );
  }
}

class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
    this.onTap,
    this.numeric,
    this.format,
  });
  final String title, value;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final double? numeric;
  final String Function(double)? format;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AppCard(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: color, size: 20),
          ),
          const Spacer(),
          if (onTap != null) Icon(Icons.chevron_right, size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
        ]),
        const SizedBox(height: AppSpacing.md),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: numeric == null || format == null
              ? Text(value, style: t.headlineSmall)
              : TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: numeric!),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => Text(format!(v), style: t.headlineSmall),
                ),
        ),
        const SizedBox(height: 2),
        Text(title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: t.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        if (subtitle != null)
          Text(subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

/// Диалог подтверждения операции
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  String confirm = 'Подтвердить',
  bool danger = false,
  Widget? details,
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(message),
          if (details != null) ...[const SizedBox(height: AppSpacing.md), details],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
        FilledButton(
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.danger) : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(confirm),
        ),
      ],
    ),
  );
  return r ?? false;
}

void showSuccess(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Row(children: [
      const Icon(Icons.check_circle_rounded, color: AppColors.success),
      const SizedBox(width: 10),
      Expanded(child: Text(text)),
    ]),
  ));
}

void showError(BuildContext context, Object error) {
  final e = AppError.from(error);
  context.appRead.reportError(e);
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    backgroundColor: e.isNetwork ? AppColors.warning : AppColors.danger,
    content: Row(children: [
      Icon(e.isNetwork ? Icons.wifi_off_rounded : Icons.error_outline_rounded, color: Colors.white),
      const SizedBox(width: 10),
      Expanded(child: Text(e.message, style: const TextStyle(color: Colors.white))),
    ]),
  ));
}

/// Выбор склада для фильтров (null — все доступные)
class WarehouseFilter extends StatelessWidget {
  const WarehouseFilter({super.key, required this.value, required this.onChanged, this.allowAll = true});
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool allowAll;
  @override
  Widget build(BuildContext context) {
    final whs = context.app.myWarehouses;
    return DropdownButtonHideUnderline(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        child: DropdownButton<String?>(
          value: whs.any((w) => w.id == value) ? value : null,
          icon: const Icon(Icons.warehouse_outlined, size: 18),
          borderRadius: BorderRadius.circular(AppRadius.md),
          items: [
            if (allowAll || whs.isEmpty) const DropdownMenuItem<String?>(value: null, child: Text('Все склады')),
            for (final w in whs) DropdownMenuItem<String?>(value: w.id, child: Text(w.name)),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.valueWidget});
  final String label;
  final String? value;
  final Widget? valueWidget;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 140,
            child: Text(label, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          Expanded(child: valueWidget ?? Text(value ?? '—', style: const TextStyle(fontWeight: FontWeight.w500))),
        ]),
      );
}

/// Баннер «Нет сети» поверх контента
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});
  @override
  Widget build(BuildContext context) {
    final net = context.app.network;
    return ValueListenableBuilder<bool>(
      valueListenable: net,
      builder: (_, online, _) => AnimatedSize(
        duration: const Duration(milliseconds: 250),
        child: online
            ? const SizedBox(width: double.infinity)
            : Material(
                color: AppColors.warning,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(children: [
                      const Icon(Icons.wifi_off_rounded, color: Colors.black87, size: 18),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text('Нет связи с сервером. Изменения не сохраняются — повторите после восстановления.',
                            style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w600, fontSize: 13)),
                      ),
                      TextButton(
                        onPressed: () => context.appRead.realtime.emit('*'),
                        child: const Text('Обновить', style: TextStyle(color: Colors.black87)),
                      ),
                    ]),
                  ),
                ),
              ),
      ),
    );
  }
}

class UserAvatar extends StatelessWidget {
  const UserAvatar(this.profile, {super.key, this.radius = 20, this.ring = false});
  final Profile? profile;
  final double radius;
  final bool ring;
  @override
  Widget build(BuildContext context) {
    final initials = Container(
      width: radius * 2,
      height: radius * 2,
      decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: Text(profile?.initials ?? '?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: radius * 0.7)),
    );
    final url = profile?.avatarUrl;
    final Widget face = url == null || url.isEmpty
        ? initials
        : ClipOval(
            child: Image.network(url, width: radius * 2, height: radius * 2, fit: BoxFit.cover,
                errorBuilder: (_, _, _) => initials),
          );
    if (!ring) return SizedBox.square(dimension: radius * 2, child: face);
    return Container(
      padding: EdgeInsets.all(radius * 0.08 + 1.5),
      decoration: const BoxDecoration(gradient: AppColors.brandGradient, shape: BoxShape.circle),
      child: Container(
        padding: EdgeInsets.all(radius * 0.05 + 1),
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surface, shape: BoxShape.circle),
        child: SizedBox.square(dimension: radius * 2, child: face),
      ),
    );
  }
}

/// Логотип EmptyShellMusic: открытая коробка склада, из которой «выходит» нота
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 40});
  final double size;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.23),
        child: Image.asset('assets/images/logo.png', width: size, height: size, filterQuality: FilterQuality.medium),
      );
}
