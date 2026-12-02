import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/config.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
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
  late final _position = TextEditingController(text: context.appRead.profile?.position);
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _position.dispose();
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
          fullName: _name.text.trim(),
          phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
          position: _position.text.trim().isEmpty ? null : _position.text.trim());
      await app.refreshProfile();
      if (mounted) showSuccess(context, 'Профиль сохранён');
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final p = app.profile;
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
                decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(AppRadius.xl)),
                child: Row(children: [
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: Colors.white24,
                    child: Text(p?.initials ?? '?', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p?.fullName ?? '', style: t.titleLarge?.copyWith(color: Colors.white)),
                      Text(p?.email ?? '', style: const TextStyle(color: Colors.white70)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)),
                        child: Text(app.role.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                      ),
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
                  TextField(controller: _position, decoration: const InputDecoration(labelText: 'Должность')),
                  const SizedBox(height: AppSpacing.md),
                  FilledButton.tonal(onPressed: _busy ? null : _save, child: const Text('Сохранить')),
                  const SizedBox(height: AppSpacing.sm),
                  Text('Роль и доступ к складам меняет только руководитель.', style: t.bodySmall),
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
