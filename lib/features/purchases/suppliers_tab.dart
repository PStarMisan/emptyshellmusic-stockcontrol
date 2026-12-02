import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';

class SuppliersTab extends StatelessWidget {
  const SuppliersTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new-supplier',
        onPressed: () async {
          if (await editSupplier(context, null) && context.mounted) context.appRead.realtime.emit('suppliers');
        },
        icon: const Icon(Icons.add_business_rounded),
        label: const Text('Поставщик'),
      ),
      body: Loader<List<Supplier>>(
        load: () => context.repo.suppliers(),
        reloadOn: const {'suppliers'},
        isEmpty: (l) => l.isEmpty,
        empty: const EmptyState(title: 'Поставщиков нет', illustration: Illustration.box),
        builder: (context, list, reload) => LayoutBuilder(builder: (context, c) {
          final cols = (c.maxWidth / 420).floor().clamp(1, 3);
          return GridView.builder(
            padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 96),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              mainAxisExtent: 170,
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
            ),
            itemCount: list.length,
            itemBuilder: (context, i) {
              final s = list[i];
              final t = Theme.of(context).textTheme;
              return FadeIn(
                index: i,
                child: AppCard(
                  onTap: () async {
                    if (await editSupplier(context, s)) reload();
                  },
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(s.name, style: t.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
                      if (s.rating != null) ...[
                        const Icon(Icons.star_rounded, color: AppColors.warning, size: 18),
                        Text(s.rating!.toStringAsFixed(1)),
                      ],
                    ]),
                    const SizedBox(height: 6),
                    _line(Icons.person_outline, s.contactPerson),
                    _line(Icons.phone_outlined, s.phone),
                    _line(Icons.mail_outline, s.email),
                    _line(Icons.place_outlined, s.address),
                    const Spacer(),
                    Row(children: [
                      StatusChip('Срок поставки ${s.leadTimeDays} дн.', color: AppColors.info),
                      const Spacer(),
                      if (s.bin != null) Text('БИН ${s.bin}', style: t.labelSmall),
                    ]),
                  ]),
                ),
              );
            },
          );
        }),
      ),
    );
  }

  Widget _line(IconData icon, String? text) => text == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Row(children: [
            Icon(icon, size: 14),
            const SizedBox(width: 6),
            Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
          ]),
        );
}

/// Диалог создания/редактирования поставщика
Future<bool> editSupplier(BuildContext context, Supplier? s) async {
  final name = TextEditingController(text: s?.name);
  final contact = TextEditingController(text: s?.contactPerson);
  final phone = TextEditingController(text: s?.phone);
  final email = TextEditingController(text: s?.email);
  final address = TextEditingController(text: s?.address);
  final bin = TextEditingController(text: s?.bin);
  final lead = TextEditingController(text: '${s?.leadTimeDays ?? 7}');
  final form = GlobalKey<FormState>();
  final repo = context.repo;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(s == null ? 'Новый поставщик' : 'Поставщик'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(controller: name, decoration: const InputDecoration(labelText: 'Название *'),
                  validator: (v) => (v ?? '').trim().length < 2 ? 'Укажите название' : null),
              const SizedBox(height: 10),
              TextFormField(controller: contact, decoration: const InputDecoration(labelText: 'Контактное лицо')),
              const SizedBox(height: 10),
              TextFormField(controller: phone, decoration: const InputDecoration(labelText: 'Телефон')),
              const SizedBox(height: 10),
              TextFormField(
                controller: email,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (v) => (v ?? '').isEmpty || (v ?? '').contains('@') ? null : 'Некорректный email',
              ),
              const SizedBox(height: 10),
              TextFormField(controller: address, decoration: const InputDecoration(labelText: 'Адрес')),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextFormField(controller: bin, decoration: const InputDecoration(labelText: 'БИН'))),
                const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: lead,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Срок поставки, дн.'),
                    validator: (v) => (int.tryParse(v ?? '') ?? -1) < 0 ? 'Число' : null,
                  ),
                ),
              ]),
            ]),
          ),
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
  );
  if (ok != true) return false;
  String? v(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
  try {
    await repo.saveSupplier(s?.id, {
      'name': name.text.trim(),
      'contact_person': v(contact),
      'phone': v(phone),
      'email': v(email),
      'address': v(address),
      'bin': v(bin),
      'lead_time_days': int.parse(lead.text),
    });
    if (context.mounted) showSuccess(context, 'Поставщик сохранён');
    return true;
  } catch (e) {
    if (context.mounted) showError(context, e);
    return false;
  }
}
