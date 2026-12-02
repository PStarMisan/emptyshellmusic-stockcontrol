import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_scope.dart';
import '../../core/config.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/fx.dart';
import '../../widgets/ui.dart';

/// Профиль: данные пользователя, тема, выход
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final _name = TextEditingController(text: context.appRead.profile?.fullName);
  late final _phone = TextEditingController(text: context.appRead.profile?.phone);
  bool _busy = false;
  bool _avatarBusy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.appRead;
    if (_name.text.trim().length < 2) {
      showError(context, Exception('VALIDATION: укажите имя'));
      return;
    }
    setState(() => _busy = true);
    try {
      await app.repo.updateOwnProfile(app.profile!.id,
          fullName: _name.text.trim(), phone: _phone.text.trim().isEmpty ? null : _phone.text.trim());
      await app.refreshProfile();
      if (mounted) showSuccess(context, 'Профиль сохранён');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeAvatar() async {
    final app = context.appRead;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Выбрать фото'),
            subtitle: const Text('JPG или PNG, обрежем до квадрата'),
            onTap: () => Navigator.pop(c, 'pick'),
          ),
          if (app.profile?.avatarUrl != null)
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: AppColors.danger),
              title: const Text('Убрать фото'),
              onTap: () => Navigator.pop(c, 'remove'),
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (action == null || !mounted) return;
    setState(() => _avatarBusy = true);
    try {
      if (action == 'remove') {
        await app.repo.removeAvatar(app.profile!.id);
      } else {
        final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 600, maxHeight: 600, imageQuality: 85);
        if (x == null) return;
        final bytes = await x.readAsBytes();
        final ext = x.name.toLowerCase().endsWith('.png') ? 'png' : 'jpg';
        await app.repo.uploadAvatar(app.profile!.id, bytes, ext);
      }
      await app.refreshProfile();
      if (mounted) {
        celebrate(context, color: AppColors.primary, icon: Icons.face_retouching_natural_rounded);
        showSuccess(context, action == 'remove' ? 'Фото убрано' : 'Аватарка обновлена');
      }
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _avatarBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final p = app.profile;
    final isManager = app.role == UserRole.manager;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Профиль')),
      body: ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.xl),
                decoration: BoxDecoration(gradient: AppColors.heroGradient, borderRadius: BorderRadius.circular(AppRadius.xl)),
                child: Row(children: [
                  // Аватарка: нажмите, чтобы сменить
                  Tooltip(
                    message: 'Сменить аватарку',
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _avatarBusy ? null : _changeAvatar,
                      child: Stack(clipBehavior: Clip.none, children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(color: Colors.white38, shape: BoxShape.circle),
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 300),
                            child: _avatarBusy
                                ? const SizedBox.square(dimension: 76, child: Center(child: EqualizerLoader(color: Colors.white)))
                                : UserAvatar(p, key: ValueKey(p?.avatarUrl), radius: 38),
                          ),
                        ),
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.25), blurRadius: 6)],
                            ),
                            child: const Icon(Icons.photo_camera_rounded, size: 16, color: AppColors.tyrian),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p?.fullName ?? '', style: t.titleLarge?.copyWith(color: Colors.white)),
                      if (p != null && p.position != null)
                        Text(p.position!, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500)),
                      Text(p?.email ?? '', style: const TextStyle(color: Colors.white70)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 6, runSpacing: 6, children: [
                        _HeaderChip(icon: Icons.badge_outlined, text: app.role.title),
                        if (p != null && p.daysInTeam != null)
                          _HeaderChip(icon: Icons.cake_outlined, text: 'В команде ${Fmt.days(p.daysInTeam!)}'),
                      ]),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: AppSpacing.lg),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Тема оформления', style: t.titleMedium),
                  const SizedBox(height: AppSpacing.md),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_outlined), label: Text('Светлая')),
                      ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_outlined), label: Text('Тёмная')),
                      ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_outlined), label: Text('Системная')),
                    ],
                    selected: {app.themeMode},
                    onSelectionChanged: (s) => app.setTheme(s.first),
                  ),
                ]),
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Личные данные', style: t.titleMedium),
                  const SizedBox(height: AppSpacing.md),
                  TextField(controller: _name, decoration: const InputDecoration(labelText: 'Имя и фамилия')),
                  const SizedBox(height: AppSpacing.md),
                  TextField(controller: _phone, decoration: const InputDecoration(labelText: 'Телефон')),
                  const SizedBox(height: AppSpacing.md),
                  // Должность — только для чтения: её назначает руководитель в разделе «Управление»
                  _PositionLabel(
                    position: p?.position,
                    hint: isManager ? 'Меняется в разделе «Управление»' : 'Назначает руководитель',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.tonal(onPressed: _busy ? null : _save, child: const Text('Сохранить')),
                  const SizedBox(height: AppSpacing.sm),
                  Text('Роль, должность и доступ к складам меняет только руководитель.', style: t.bodySmall),
                ]),
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Доступные склады', style: t.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  if (app.myWarehouses.isEmpty) const Text('Нет доступа ни к одному складу'),
                  for (final w in app.myWarehouses)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.warehouse_outlined),
                      title: Text(w.name),
                      subtitle: Text(w.address ?? ''),
                    ),
                  const Divider(),
                  _Permissions(role: app.role),
                ]),
              ),
              const SizedBox(height: AppSpacing.md),
              ValueListenableBuilder<bool>(
                valueListenable: app.realtime.connected,
                builder: (_, ok, _) => ListTile(
                  leading: Icon(ok ? Icons.sync_rounded : Icons.sync_disabled_rounded, color: ok ? AppColors.success : AppColors.warning),
                  title: Text(ok ? 'Realtime: подключено' : 'Realtime: переподключение…'),
                  subtitle: const Text('Остатки и статусы обновляются автоматически на всех устройствах'),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: () async {
                  final ok = await confirmAction(context, title: 'Выйти из аккаунта?', message: 'Вы сможете войти снова.');
                  if (ok) await app.signOut();
                },
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Выйти'),
              ),
              const SizedBox(height: AppSpacing.lg),
              Text('${AppConfig.appName} ${AppConfig.appSubtitle} · v1.0.0', textAlign: TextAlign.center, style: t.bodySmall),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _Permissions extends StatelessWidget {
  const _Permissions({required this.role});
  final UserRole role;
  @override
  Widget build(BuildContext context) {
    final rights = switch (role) {
      UserRole.manager => ['Аналитика и дашборд', 'Цены и закупочная стоимость', 'Сотрудники и склады', 'Подтверждение инвентаризаций'],
      UserRole.storekeeper => ['Приёмка, выдача, списание, возврат', 'Перемещения между складами', 'Инвентаризация', 'Выдача по заявкам'],
      UserRole.buyer => ['Поставщики', 'Заказы и закупочные цены', 'Рекомендации по закупкам'],
      UserRole.employee => ['Заявки на материалы', 'Своя история получения', 'Просмотр наличия'],
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Права роли «${role.title}»', style: Theme.of(context).textTheme.titleSmall),
      const SizedBox(height: 6),
      for (final r in rights)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            const Icon(Icons.check_rounded, size: 16, color: AppColors.success),
            const SizedBox(width: 6),
            Text(r),
          ]),
        ),
    ]);
  }
}


class _HeaderChip extends StatelessWidget {
  const _HeaderChip({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12)),
        ]),
      );
}


class _PositionLabel extends StatelessWidget {
  const _PositionLabel({required this.position, required this.hint});
  final String? position;
  final String hint;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: Row(children: [
        Icon(Icons.work_outline_rounded, color: scheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Должность', style: t.labelMedium?.copyWith(color: scheme.onSurfaceVariant)),
            const SizedBox(height: 2),
            Text(position ?? 'не назначена', style: t.titleMedium),
            const SizedBox(height: 2),
            Row(children: [
              Icon(Icons.lock_outline_rounded, size: 12, color: scheme.onSurfaceVariant),
              const SizedBox(width: 4),
              Flexible(child: Text(hint, style: t.labelSmall?.copyWith(color: scheme.onSurfaceVariant))),
            ]),
          ]),
        ),
      ]),
    );
  }
}
