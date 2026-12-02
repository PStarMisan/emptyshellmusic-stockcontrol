import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/ids.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/fx.dart';
import '../../widgets/home_banner.dart';
import '../../widgets/states.dart';
import '../../widgets/ui.dart';
import '../operations/product_picker.dart';

/// Заявки сотрудников. mine=true — личный кабинет сотрудника.
class RequestsPage extends StatefulWidget {
  const RequestsPage({super.key, this.mine = false});
  final bool mine;
  @override
  State<RequestsPage> createState() => _RequestsPageState();
}

class _RequestsPageState extends State<RequestsPage> {
  String? _status;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final canCreate = widget.mine || app.role == UserRole.employee;
    return Scaffold(
      appBar: AppBar(title: Text(widget.mine ? 'Мои заявки' : 'Заявки сотрудников')),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RequestCreatePage())),
              icon: const Icon(Icons.add),
              label: const Text('Новая заявка'),
            )
          : null,
      body: Column(children: [
        if (widget.mine)
          const Padding(
            padding: EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, 0),
            child: HomeBanner(subtitle: 'Струны, кабели, медиаторы и всё для работы — оформите заявку, кладовщик выдаст со склада'),
          ),
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: 8),
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(label: const Text('Все'), selected: _status == null, onSelected: (_) => setState(() => _status = null)),
              ),
              for (final e in StockRequest.statusTitles.entries)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    avatar: Icon(Icons.circle, size: 10, color: statusColor(e.key)),
                    label: Text(e.value),
                    selected: _status == e.key,
                    onSelected: (_) => setState(() => _status = e.key),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: Loader<List<StockRequest>>(
            deps: [_status],
            reloadOn: const {'requests'},
            load: () => context.repo.requests(employeeId: widget.mine ? app.profile?.id : null, status: _status),
            isEmpty: (l) => l.isEmpty,
            empty: EmptyState(
              illustration: Illustration.notes,
              title: widget.mine ? 'У вас пока нет заявок' : 'Заявок нет',
              message: widget.mine ? 'Создайте заявку на струны, кабели и другие материалы' : null,
            ),
            builder: (context, list, _) => ListView.separated(
              padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, 96),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, i) => FadeIn(index: i, child: _card(context, list[i])),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _card(BuildContext context, StockRequest r) {
    final t = Theme.of(context).textTheme;
    final app = context.app;
    return AppCard(
      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RequestPage(requestId: r.id))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text(r.number, style: t.titleMedium),
          const SizedBox(width: 8),
          StatusChip(r.statusTitle, color: statusColor(r.status)),
          const Spacer(),
          Text(Fmt.relative(r.createdAt), style: t.labelSmall),
        ]),
        const SizedBox(height: 4),
        if (!widget.mine) Text(r.employeeName ?? '', style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
        Text('${app.warehouseName(r.warehouseId)} · ${r.items.length} ${Fmt.plural(r.items.length, 'позиция', 'позиции', 'позиций')}',
            style: t.bodySmall),
        const SizedBox(height: 4),
        Text(
          r.items.map((i) => '${i.product?.name ?? ''} × ${Fmt.qty(i.quantity)}').join(', '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: t.bodySmall,
        ),
        if (r.status == 'rejected' && r.rejectReason != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Причина: ${r.rejectReason}', style: t.bodySmall?.copyWith(color: AppColors.danger)),
          ),
      ]),
    );
  }
}

class RequestData {
  final StockRequest request;
  final Map<String, double> stock;
  const RequestData(this.request, this.stock);
}

class RequestPage extends StatelessWidget {
  const RequestPage({super.key, required this.requestId});
  final String requestId;

  Future<RequestData> _load(BuildContext context) async {
    final repo = context.repo;
    final isEmployee = context.appRead.role == UserRole.employee;
    final r = await repo.request(requestId);
    if (r == null) throw Exception('NOT_FOUND: заявка не найдена');
    final stock = <String, double>{};
    if (!isEmployee) {
      final products = await repo.products();
      for (final p in products) {
        for (final b in p.balances.where((b) => b.warehouseId == r.warehouseId)) {
          stock[p.id] = b.quantity;
        }
      }
    }
    return RequestData(r, stock);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Заявка')),
      body: Loader<RequestData>(
        load: () => _load(context),
        reloadOn: const {'requests', 'stock_balances'},
        builder: (context, d, _) => _body(context, d),
      ),
    );
  }

  Widget _body(BuildContext context, RequestData d) {
    final r = d.request;
    final app = context.app;
    final t = Theme.of(context).textTheme;
    final canDecide = (app.role == UserRole.manager || app.role == UserRole.storekeeper) && r.status == 'new';
    final canIssue = (app.role == UserRole.manager || app.role == UserRole.storekeeper) && r.status == 'approved';
    final steps = ['new', 'approved', 'issued'];
    final stepIndex = r.status == 'rejected' ? 1 : steps.indexOf(r.status);
    return ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(r.number, style: t.headlineSmall),
                  const SizedBox(width: 10),
                  StatusChip(r.statusTitle, color: statusColor(r.status)),
                ]),
                const SizedBox(height: AppSpacing.md),
                Row(children: [
                  for (var i = 0; i < 3; i++) ...[
                    Expanded(
                      child: Column(children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 400),
                          height: 6,
                          decoration: BoxDecoration(
                            color: i <= stepIndex
                                ? (r.status == 'rejected' && i == 1 ? AppColors.danger : AppColors.primary)
                                : Theme.of(context).colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          i == 1 && r.status == 'rejected' ? 'Отклонена' : StockRequest.statusTitles[steps[i]]!,
                          style: t.labelSmall,
                        ),
                      ]),
                    ),
                    if (i < 2) const SizedBox(width: 6),
                  ],
                ]),
                const SizedBox(height: AppSpacing.md),
                InfoRow('Сотрудник', r.employeeName),
                InfoRow('Склад', app.warehouseName(r.warehouseId)),
                InfoRow('Создана', Fmt.dateTime(r.createdAt)),
                if (r.decidedAt != null) InfoRow('Рассмотрена', Fmt.dateTime(r.decidedAt)),
                if (r.issuedAt != null) InfoRow('Выдана', Fmt.dateTime(r.issuedAt)),
                if (r.comment != null) InfoRow('Комментарий', r.comment),
                if (r.rejectReason != null) InfoRow('Причина отказа', r.rejectReason),
              ]),
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Padding(padding: const EdgeInsets.all(4), child: Text('Товары', style: t.titleMedium)),
                for (final i in r.items)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: ProductThumb(imagePath: i.product?.imagePath, categoryId: i.product?.categoryId, size: 40),
                    title: Text(i.product?.displayName ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: d.stock.isEmpty
                        ? null
                        : Text('На складе: ${Fmt.qty(d.stock[i.productId] ?? 0)}',
                            style: TextStyle(color: (d.stock[i.productId] ?? 0) < i.quantity ? AppColors.danger : null)),
                    trailing: Text(Fmt.qtyUnit(i.quantity, i.product?.unit ?? 'pcs'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
              ]),
            ),
            const SizedBox(height: AppSpacing.lg),
            if (canDecide)
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _reject(context, r),
                    icon: const Icon(Icons.close_rounded, color: AppColors.danger),
                    label: const Text('Отклонить'),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _approve(context, r),
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('Одобрить'),
                  ),
                ),
              ]),
            if (canDecide)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('Одобрение не списывает товар — списание происходит при выдаче.', style: t.bodySmall, textAlign: TextAlign.center),
              ),
            if (canIssue) _IssueButton(request: r),
          ]),
        ),
      ),
    ]);
  }

  Future<void> _approve(BuildContext context, StockRequest r) async {
    final ok = await confirmAction(context, title: 'Одобрить заявку ${r.number}?', message: 'Сотрудник увидит новый статус.');
    if (!ok || !context.mounted) return;
    try {
      await context.repo.decideRequest(r.id, true, null);
      if (context.mounted) showSuccess(context, 'Заявка одобрена');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _reject(BuildContext context, StockRequest r) async {
    final c = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Отклонить заявку'),
        content: TextField(controller: c, autofocus: true, decoration: const InputDecoration(labelText: 'Причина *')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('Отмена')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(d, c.text.trim()),
            child: const Text('Отклонить'),
          ),
        ],
      ),
    );
    if (reason == null || !context.mounted) return;
    if (reason.isEmpty) {
      showError(context, Exception('VALIDATION: укажите причину отклонения'));
      return;
    }
    try {
      await context.repo.decideRequest(r.id, false, reason);
      if (context.mounted) showSuccess(context, 'Заявка отклонена');
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }
}

/// Выдача по заявке: один operation_id на кнопку — повторная отправка безопасна
class _IssueButton extends StatefulWidget {
  const _IssueButton({required this.request});
  final StockRequest request;
  @override
  State<_IssueButton> createState() => _IssueButtonState();
}

class _IssueButtonState extends State<_IssueButton> {
  final _op = Ids.uuidV4();
  bool _busy = false;
  bool _unknown = false;

  Future<void> _issue() async {
    final r = widget.request;
    if (!_unknown) {
      final ok = await confirmAction(context,
          title: 'Выдать по заявке ${r.number}?',
          message: 'Товар будет списан со склада «${context.appRead.warehouseName(r.warehouseId)}». Повторная выдача невозможна.');
      if (!ok || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      final dup = await context.repo.issueRequest(_op, r.id);
      if (mounted) {
        if (!dup) celebrate(context, icon: Icons.outbox_rounded);
        showSuccess(context, dup ? 'Заявка уже была выдана этим запросом' : 'Товар выдан ${r.employeeName ?? ''}');
      }
    } catch (e) {
      if (!mounted) return;
      final err = AppError.from(e);
      if (err.isNetwork) setState(() => _unknown = true);
      showError(context, err);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FilledButton.icon(
          onPressed: _busy ? null : _issue,
          icon: _busy
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.outbox_rounded),
          label: Text(_unknown ? 'Проверить и выдать' : 'Выдать товар'),
        ),
        if (_unknown)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Связь прервалась — результат неизвестен. Повтор с тем же operation_id не задвоит выдачу.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.warning)),
          ),
      ]);
}

/// Создание заявки сотрудником
class RequestCreatePage extends StatefulWidget {
  const RequestCreatePage({super.key});
  @override
  State<RequestCreatePage> createState() => _RequestCreatePageState();
}

class _RequestCreatePageState extends State<RequestCreatePage> {
  String? _warehouseId;
  final _comment = TextEditingController();
  final List<(Product, TextEditingController)> _items = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final whs = context.appRead.myWarehouses;
      setState(() => _warehouseId = whs.isEmpty ? null : whs.first.id);
    });
  }

  @override
  void dispose() {
    _comment.dispose();
    for (final i in _items) {
      i.$2.dispose();
    }
    super.dispose();
  }

  Future<void> _add() async {
    final p = await pickProduct(context, warehouseId: _warehouseId);
    if (p == null) return;
    if (_items.any((i) => i.$1.id == p.id)) return;
    setState(() => _items.add((p, TextEditingController(text: '1'))));
  }

  Future<void> _submit() async {
    if (_warehouseId == null) {
      showError(context, Exception('VALIDATION: у вас нет доступа ни к одному складу — обратитесь к руководителю'));
      return;
    }
    if (_items.isEmpty) {
      showError(context, Exception('VALIDATION: добавьте хотя бы один товар'));
      return;
    }
    final payload = <Map<String, dynamic>>[];
    for (final (p, c) in _items) {
      final q = Fmt.parseQty(c.text);
      if (q == null || q <= 0 || (Fmt.isDiscrete(p.unit) && q != q.roundToDouble())) {
        showError(context, Exception('VALIDATION: проверьте количество «${p.name}»'));
        return;
      }
      payload.add({'product_id': p.id, 'quantity': q});
    }
    setState(() => _busy = true);
    try {
      await context.repo.createRequest(_warehouseId!, payload, _comment.text.trim().isEmpty ? null : _comment.text.trim());
      if (!mounted) return;
      celebrate(context, color: AppColors.secondary, icon: Icons.send_rounded);
      showSuccess(context, 'Заявка отправлена');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final whs = context.app.myWarehouses;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Новая заявка')),
      body: ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  DropdownButtonFormField<String>(
                    key: ValueKey('wh-$_warehouseId'),
                    initialValue: _warehouseId,
                    decoration: const InputDecoration(labelText: 'Склад'),
                    items: [for (final w in whs) DropdownMenuItem(value: w.id, child: Text(w.name))],
                    onChanged: (v) => setState(() => _warehouseId = v),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(controller: _comment, decoration: const InputDecoration(labelText: 'Для чего нужно (комментарий)')),
                ]),
              ),
              const SizedBox(height: AppSpacing.md),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text('Товары', style: t.titleMedium)),
                    TextButton.icon(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Добавить')),
                  ]),
                  if (_items.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('Выберите товары и количество')),
                  for (final (p, c) in _items)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: ProductThumb(imagePath: p.imagePath, categoryId: p.categoryId, size: 40),
                      title: Text(p.displayName, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                        SizedBox(
                          width: 80,
                          child: TextField(
                            controller: c,
                            textAlign: TextAlign.end,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(isDense: true, suffixText: Fmt.unitName(p.unit)),
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => setState(() => _items.removeWhere((i) => i.$1.id == p.id)),
                        ),
                      ]),
                    ),
                ]),
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton.icon(
                onPressed: _busy ? null : _submit,
                icon: const Icon(Icons.send_rounded),
                label: const Text('Отправить заявку'),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
