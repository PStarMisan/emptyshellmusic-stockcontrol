import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/geo.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';

/// Управление пользователями (роли, доступ к складам) и складами — только руководитель
class AdminPage extends StatelessWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Управление'),
          bottom: const TabBar(tabs: [
            Tab(icon: Icon(Icons.group_rounded), text: 'Сотрудники'),
            Tab(icon: Icon(Icons.warehouse_rounded), text: 'Склады'),
          ]),
        ),
        body: const TabBarView(children: [_UsersTab(), _WarehousesTab()]),
      ),
    );
  }
}

class _UsersTab extends StatelessWidget {
  const _UsersTab();

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return Loader<List<Profile>>(
      load: () => context.repo.profiles(),
      reloadOn: const {'profiles'},
      builder: (context, list, reload) => ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          AppCard(
            child: Row(children: [
              const Icon(Icons.info_outline_rounded, color: AppColors.info),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Новые сотрудники регистрируются сами и получают роль «Сотрудник» без доступа к складам. '
                  'Роль меняет только руководитель — из обычного профиля это невозможно (защищено в БД).',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ]),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final role in UserRole.values) ...[
            SectionHeader('${role.title} (${list.where((p) => p.role == role).length})'),
            for (final p in list.where((p) => p.role == role))
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
                  onTap: () async {
                    if (await _edit(context, p)) {
                      reload();
                    }
                  },
                  child: Row(children: [
                    UserAvatar(p, ring: p.avatarUrl != null),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('${p.email}${p.position != null ? ' · ${p.position}' : ''}',
                            style: Theme.of(context).textTheme.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (p.role == UserRole.storekeeper || p.role == UserRole.employee)
                          Text(
                            p.warehouseIds.isEmpty
                                ? 'Нет доступа к складам'
                                : 'Склады: ${p.warehouseIds.map(app.warehouseName).join(', ')}',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: p.warehouseIds.isEmpty ? AppColors.warning : null),
                          ),
                      ]),
                    ),
                    if (!p.isActive) const StatusChip('отключён', color: AppColors.danger),
                    const Icon(Icons.chevron_right),
                  ]),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Future<bool> _edit(BuildContext context, Profile p) async {
    final app = context.appRead;
    var role = p.role;
    var active = p.isActive;
    final whs = {...p.warehouseIds};
    final name = TextEditingController(text: p.fullName);
    final position = TextEditingController(text: p.position);
    var hired = p.hiredAt;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(p.email),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                TextField(controller: name, decoration: const InputDecoration(labelText: 'Имя')),
                const SizedBox(height: 10),
                TextField(
                  controller: position,
                  decoration: const InputDecoration(
                    labelText: 'Должность',
                    prefixIcon: Icon(Icons.work_outline_rounded),
                    helperText: 'Меняет только руководитель — сотрудник видит её в профиле',
                  ),
                ),
                const SizedBox(height: 6),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_available_rounded),
                  title: const Text('Дата приёма'),
                  subtitle: Text(hired == null
                      ? 'не указана'
                      : '${Fmt.date(hired)} · в команде ${Fmt.days(DateTime.now().difference(hired!).inDays)}'),
                  trailing: const Icon(Icons.edit_calendar_outlined),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: c,
                      initialDate: hired ?? DateTime.now(),
                      firstDate: DateTime(2010),
                      lastDate: DateTime.now(),
                    );
                    if (d != null) set(() => hired = d);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<UserRole>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'Роль'),
                  items: [for (final r in UserRole.values) DropdownMenuItem(value: r, child: Text(r.title))],
                  onChanged: (v) => set(() => role = v ?? role),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Аккаунт активен'),
                  value: active,
                  onChanged: (v) => set(() => active = v),
                ),
                const SizedBox(height: 6),
                Text('Доступ к складам', style: Theme.of(c).textTheme.titleSmall),
                Text('Руководитель и снабженец видят все склады', style: Theme.of(c).textTheme.bodySmall),
                for (final w in app.warehouses)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: whs.contains(w.id),
                    title: Text(w.name),
                    subtitle: Text(w.code),
                    onChanged: (v) => set(() => v == true ? whs.add(w.id) : whs.remove(w.id)),
                  ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Сохранить')),
          ],
        ),
      ),
    );
    if (ok != true) return false;
    try {
      await app.repo.adminUpdateUser(p.id, role.name, active, name.text, position.text);
      await app.repo.setPosition(p.id, position.text, hired);
      await app.repo.setWarehouseAccess(p.id, whs.toList());
      if (p.id == app.profile?.id) await app.refreshProfile();
      if (context.mounted) showSuccess(context, 'Сохранено');
      return true;
    } catch (e) {
      if (context.mounted) showError(context, e);
      return false;
    }
  }
}

class _WarehousesTab extends StatelessWidget {
  const _WarehousesTab();

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-wh',
        onPressed: () => _edit(context, null),
        icon: const Icon(Icons.add),
        label: const Text('Склад'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
                child: Row(children: [
                  const Icon(Icons.map_rounded, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Склады на карте', style: Theme.of(context).textTheme.titleMedium)),
                  Text('${app.warehouses.where((w) => w.hasGeo).length} из ${app.warehouses.length} с координатами',
                      style: Theme.of(context).textTheme.bodySmall),
                ]),
              ),
              WarehouseMap(warehouses: app.warehouses, height: 300),
            ]),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final w in app.warehouses)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: AppCard(
                onTap: () => _edit(context, w),
                child: Row(children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(12)),
                    child: const Icon(Icons.warehouse_rounded, color: Colors.white),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${w.name} (${w.code})', style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(w.address ?? '', style: Theme.of(context).textTheme.bodySmall),
                      if (w.description != null) Text(w.description!, style: Theme.of(context).textTheme.labelSmall),
                    ]),
                  ),
                  StatusChip(w.isActive ? 'активен' : 'закрыт', color: w.isActive ? AppColors.success : AppColors.danger),
                ]),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context, Warehouse? w) async {
    final app = context.appRead;
    final code = TextEditingController(text: w?.code);
    final name = TextEditingController(text: w?.name);
    final address = TextEditingController(text: w?.address);
    final description = TextEditingController(text: w?.description);
    final lat = TextEditingController(text: w?.lat?.toString());
    final lng = TextEditingController(text: w?.lng?.toString());
    var active = w?.isActive ?? true;
    final form = GlobalKey<FormState>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(w == null ? 'Новый склад' : 'Склад'),
          content: SizedBox(
            width: 420,
            child: Form(
              key: form,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                  controller: code,
                  decoration: const InputDecoration(labelText: 'Код (латиница, напр. EVENT)'),
                  validator: (v) => RegExp(r'^[A-Z0-9-]{2,12}$').hasMatch((v ?? '').trim().toUpperCase()) ? null : '2–12 символов A-Z, 0-9',
                ),
                const SizedBox(height: 10),
                TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Название'),
                    validator: (v) => (v ?? '').trim().isEmpty ? 'Обязательно' : null),
                const SizedBox(height: 10),
                TextFormField(controller: address, decoration: const InputDecoration(labelText: 'Адрес')),
                const SizedBox(height: 10),
                TextFormField(controller: description, decoration: const InputDecoration(labelText: 'Описание')),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: TextFormField(
                      controller: lat,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                      decoration: const InputDecoration(labelText: 'Широта', hintText: '43.2389'),
                      validator: (v) => _coord(v, 90),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextFormField(
                      controller: lng,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                      decoration: const InputDecoration(labelText: 'Долгота', hintText: '76.8897'),
                      validator: (v) => _coord(v, 180),
                    ),
                  ),
                ]),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Активен'),
                  value: active,
                  onChanged: (v) => set(() => active = v),
                ),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(c, true);
              },
              child: const Text('Сохранить'),
            ),
          ],
        ),
      ),
    );
    if (ok != true) return;
    try {
      await app.repo.saveWarehouse(w?.id, {
        'code': code.text.trim().toUpperCase(),
        'name': name.text.trim(),
        'address': address.text.trim().isEmpty ? null : address.text.trim(),
        'description': description.text.trim().isEmpty ? null : description.text.trim(),
        'lat': double.tryParse(lat.text.trim().replaceAll(',', '.')),
        'lng': double.tryParse(lng.text.trim().replaceAll(',', '.')),
        'is_active': active,
      });
      await app.refreshWarehouses();
      if (context.mounted) showSuccess(context, 'Склад сохранён');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  /// Координата пустая или число в пределах ±limit
  static String? _coord(String? v, int limit) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return null;
    final d = double.tryParse(t.replaceAll(',', '.'));
    return d == null || d.abs() > limit ? 'Число от −$limit до $limit' : null;
  }
}
