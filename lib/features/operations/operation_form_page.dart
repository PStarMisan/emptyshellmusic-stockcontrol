import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/app_scope.dart';
import '../../core/errors.dart';
import '../../core/format.dart';
import '../../core/ids.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/fx.dart';
import '../../widgets/ui.dart';
import '../scanner/scanner_page.dart';
import 'product_picker.dart';

/// Складская операция: приёмка, выдача, списание, возврат, перемещение.
/// operation_id генерируется один раз на форму и сохраняется до успеха —
/// при потере сети повторная отправка не создаст дубль.
class OperationFormPage extends StatefulWidget {
  const OperationFormPage({super.key, this.initialType = MovementType.receipt, this.product});
  final MovementType initialType;
  final Product? product;
  @override
  State<OperationFormPage> createState() => _OperationFormPageState();
}

enum _Phase { editing, sending, unknown, done }

class _OperationFormPageState extends State<OperationFormPage> {
  final _form = GlobalKey<FormState>();
  late MovementType _type = widget.initialType;
  Product? _product;
  String? _warehouseId;
  String? _toWarehouseId;
  final _qty = TextEditingController();
  final _recipientName = TextEditingController();
  final _reason = TextEditingController();
  final _comment = TextEditingController();
  String? _recipientId;
  Movement? _returnOf;
  String? _attachmentPath;
  bool _uploading = false;
  String _operationId = Ids.uuidV4();
  _Phase _phase = _Phase.editing;
  String? _resultText;
  List<Profile> _people = const [];
  List<Movement> _issues = const [];

  static const _writeoffReasons = [
    'Брак при приёмке',
    'Повреждение при транспортировке',
    'Использовано на демо-стенде',
    'Износ демонстрационного образца',
    'Заводской брак, возврат невозможен',
  ];

  @override
  void initState() {
    super.initState();
    _product = widget.product;
    WidgetsBinding.instance.addPostFrameCallback((_) => _init());
  }

  Future<void> _init() async {
    final app = context.appRead;
    final mine = app.myWarehouses;
    setState(() {
      _warehouseId = app.selectedWarehouseId ?? (mine.isNotEmpty ? mine.first.id : null);
      if (_product != null && !_product!.balances.any((b) => b.warehouseId == _warehouseId)) {
        final b = _product!.balances.where((b) => mine.any((w) => w.id == b.warehouseId));
        if (b.isNotEmpty) _warehouseId = b.first.warehouseId;
      }
    });
    try {
      final people = await app.repo.profiles();
      if (mounted) setState(() => _people = people.where((p) => p.isActive).toList());
    } catch (_) {}
    _loadIssues();
  }

  Future<void> _loadIssues() async {
    if (_type != MovementType.ret || _product == null || _warehouseId == null) return;
    try {
      final l = await context.repo.issuesForReturn(_product!.id, _warehouseId!);
      if (mounted) setState(() => _issues = l);
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  void dispose() {
    for (final c in [_qty, _recipientName, _reason, _comment]) {
      c.dispose();
    }
    super.dispose();
  }

  double get _available => _product == null
      ? 0
      : _product!.balances.where((b) => b.warehouseId == _warehouseId).fold(0.0, (s, b) => s + b.quantity);

  bool get _outgoing => _type == MovementType.issue || _type == MovementType.writeoff || _type == MovementType.transfer;

  void _setType(MovementType t) {
    setState(() {
      _type = t;
      _returnOf = null;
      _issues = const [];
    });
    _loadIssues();
  }

  Future<void> _pick() async {
    final p = await pickProduct(context, warehouseId: _warehouseId);
    if (p != null) {
      setState(() {
        _product = p;
        _returnOf = null;
      });
      _loadIssues();
    }
  }

  Future<void> _scan() async {
    final p = await Navigator.of(context)
        .push<Product>(MaterialPageRoute(builder: (_) => const ScannerPage(standalone: true, pickMode: true)));
    if (p != null) {
      setState(() {
        _product = p;
        _returnOf = null;
      });
      _loadIssues();
    }
  }

  Future<void> _attach() async {
    final repo = context.repo;
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 80);
      if (x == null) return;
      setState(() => _uploading = true);
      final path = await repo.uploadAttachment(await x.readAsBytes(), x.name);
      if (mounted) setState(() => _attachmentPath = path);
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _submit({bool recheck = false}) async {
    if (!recheck) {
      if (!_form.currentState!.validate()) return;
      if (_product == null) {
        showError(context, Exception('VALIDATION: выберите товар'));
        return;
      }
      final qty = Fmt.parseQty(_qty.text)!;
      final app = context.appRead;
      final ok = await confirmAction(
        context,
        title: 'Провести: ${_type.title.toLowerCase()}?',
        message: 'После проведения операцию нельзя изменить или удалить.',
        confirm: 'Провести',
        danger: _type == MovementType.writeoff,
        details: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          InfoRow('Товар', _product!.displayName),
          InfoRow('Количество', Fmt.qtyUnit(qty, _product!.unit)),
          InfoRow(_type == MovementType.transfer ? 'Откуда' : 'Склад', app.warehouseName(_warehouseId)),
          if (_type == MovementType.transfer) InfoRow('Куда', app.warehouseName(_toWarehouseId)),
          if (_type == MovementType.issue) InfoRow('Получатель', _recipientLabel()),
          if (_type == MovementType.writeoff) InfoRow('Причина', _reason.text),
        ]),
      );
      if (!ok || !mounted) return;
    }
    setState(() => _phase = _Phase.sending);
    try {
      final r = await context.repo.stockOperation(
        operationId: _operationId,
        type: _type.code,
        productId: _product!.id,
        warehouseId: _warehouseId!,
        quantity: Fmt.parseQty(_qty.text)!,
        toWarehouseId: _type == MovementType.transfer ? _toWarehouseId : null,
        recipientId: _type == MovementType.issue ? _recipientId : null,
        recipientName: _type == MovementType.issue && _recipientId == null ? _recipientName.text.trim() : null,
        reason: _type == MovementType.writeoff ? _reason.text.trim() : null,
        returnOf: _type == MovementType.ret ? _returnOf?.id : null,
        attachmentPath: _attachmentPath,
        comment: _comment.text.trim().isEmpty ? null : _comment.text.trim(),
      );
      if (!mounted) return;
      context.appRead.reportOk();
      if (!r.duplicate) celebrate(context, color: movementColor(_type), icon: movementIcon(_type));
      setState(() {
        _phase = _Phase.done;
        _resultText = r.duplicate
            ? 'Операция уже была проведена ранее (повторный запрос не создал дубль). Остаток: ${Fmt.qty(r.balanceAfter)}'
            : 'Проведено №${r.movementId}. Остаток на складе: ${Fmt.qtyUnit(r.balanceAfter, _product!.unit)}';
      });
    } catch (e) {
      if (!mounted) return;
      final err = AppError.from(e);
      if (err.isNetwork) {
        context.appRead.reportError(err);
        setState(() => _phase = _Phase.unknown); // нет ложного успеха: результат неизвестен
      } else {
        setState(() => _phase = _Phase.editing);
        showError(context, err);
      }
    }
  }

  String _recipientLabel() {
    if (_recipientId != null) {
      return _people.firstWhere((p) => p.id == _recipientId, orElse: () => _people.first).fullName;
    }
    return _recipientName.text;
  }

  void _newOperation() {
    setState(() {
      _operationId = Ids.uuidV4();
      _phase = _Phase.editing;
      _qty.clear();
      _comment.clear();
      _attachmentPath = null;
      _returnOf = null;
      _resultText = null;
    });
    if (widget.product == null) setState(() => _product = null);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final whs = app.myWarehouses;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Складская операция')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: _phase == _Phase.done || _phase == _Phase.unknown ? _resultView(context) : _formView(context, whs, t),
          ),
        ),
      ),
    );
  }

  Widget _resultView(BuildContext context) {
    final done = _phase == _Phase.done;
    return Padding(
      key: ValueKey(_phase),
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.6, end: 1),
          duration: const Duration(milliseconds: 500),
          curve: Curves.elasticOut,
          builder: (_, v, c) => Transform.scale(scale: v, child: c),
          child: Icon(done ? Icons.check_circle_rounded : Icons.help_rounded,
              size: 96, color: done ? AppColors.success : AppColors.warning),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(done ? 'Операция проведена' : 'Результат неизвестен', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: AppSpacing.sm),
        Text(
          done
              ? _resultText ?? ''
              : 'Связь прервалась во время отправки. Операция могла не дойти до сервера или уже быть проведена. '
                  'Нажмите «Проверить» после восстановления сети — запрос с тем же operation_id не создаст дубль.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpacing.sm),
        SelectableText('operation_id: $_operationId', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: AppSpacing.xl),
        Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.center, children: [
          if (!done)
            FilledButton.icon(
              onPressed: () => _submit(recheck: true),
              icon: const Icon(Icons.sync_rounded),
              label: const Text('Проверить и повторить'),
            ),
          if (done) FilledButton.icon(onPressed: _newOperation, icon: const Icon(Icons.add), label: const Text('Новая операция')),
          OutlinedButton(onPressed: () => Navigator.maybePop(context), child: const Text('Закрыть')),
        ]),
      ]),
    );
  }

  Widget _formView(BuildContext context, List<Warehouse> whs, TextTheme t) {
    final sending = _phase == _Phase.sending;
    final unit = _product?.unit ?? 'pcs';
    final employees = _people.where((p) => p.role == UserRole.employee).toList();
    return Form(
      key: _form,
      child: ListView(padding: const EdgeInsets.all(AppSpacing.lg), children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final type in [MovementType.receipt, MovementType.issue, MovementType.writeoff, MovementType.ret, MovementType.transfer])
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  avatar: Icon(movementIcon(type), size: 18, color: _type == type ? null : movementColor(type)),
                  label: Text(type.title),
                  selected: _type == type,
                  onSelected: sending ? null : (_) => _setType(type),
                ),
              ),
          ]),
        ),
        const SizedBox(height: AppSpacing.lg),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Товар', style: t.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            if (_product == null)
              Row(children: [
                Expanded(
                  child: OutlinedButton.icon(onPressed: _pick, icon: const Icon(Icons.search), label: const Text('Найти товар')),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                      onPressed: _scan, icon: const Icon(Icons.qr_code_scanner_rounded), label: const Text('Сканировать')),
                ),
              ])
            else
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ProductThumb(imagePath: _product!.imagePath, categoryId: _product!.categoryId),
                title: Text(_product!.displayName),
                subtitle: Text('${_product!.sku} · на складе: ${Fmt.qtyUnit(_available, unit)}'),
                trailing: IconButton(icon: const Icon(Icons.swap_horiz_rounded), tooltip: 'Другой товар', onPressed: _pick),
              ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              key: ValueKey('wh-$_warehouseId'),
              initialValue: whs.any((w) => w.id == _warehouseId) ? _warehouseId : null,
              decoration: InputDecoration(labelText: _type == MovementType.transfer ? 'Склад-отправитель' : 'Склад'),
              items: [for (final w in whs) DropdownMenuItem(value: w.id, child: Text(w.name))],
              onChanged: (v) {
                setState(() => _warehouseId = v);
                _loadIssues();
              },
              validator: (v) => v == null ? 'Выберите склад' : null,
            ),
            if (_type == MovementType.transfer) ...[
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<String>(
                key: ValueKey('to-$_warehouseId-$_toWarehouseId'),
                initialValue: _toWarehouseId == _warehouseId ? null : _toWarehouseId,
                decoration: const InputDecoration(labelText: 'Склад-получатель'),
                items: [
                  for (final w in whs.where((w) => w.id != _warehouseId)) DropdownMenuItem(value: w.id, child: Text(w.name)),
                ],
                onChanged: (v) => setState(() => _toWarehouseId = v),
                validator: (v) => v == null || v == _warehouseId ? 'Выберите другой склад' : null,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            TextFormField(
              controller: _qty,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Количество, ${Fmt.unitName(unit)}',
                helperText: _outgoing && _product != null ? 'Доступно: ${Fmt.qtyUnit(_available, unit)}' : null,
              ),
              validator: (v) {
                final q = Fmt.parseQty(v ?? '');
                if (q == null || q <= 0) return 'Количество должно быть больше нуля';
                if (Fmt.isDiscrete(unit) && q != q.roundToDouble()) return 'Для штучного товара — только целое';
                if (_outgoing && _product != null && q > _available) {
                  return 'Недостаточно на складе (доступно ${Fmt.qty(_available)})';
                }
                if (_type == MovementType.ret && _returnOf != null && q > _returnOf!.quantity) {
                  return 'Нельзя вернуть больше выданного (${Fmt.qty(_returnOf!.quantity)})';
                }
                return null;
              },
            ),
          ]),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_type == MovementType.issue)
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Получатель', style: t.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              DropdownButtonFormField<String?>(
                key: ValueKey('rcp-${employees.length}'),
                initialValue: _recipientId,
                decoration: const InputDecoration(labelText: 'Сотрудник'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('— другой получатель (ввести) —')),
                  for (final p in employees) DropdownMenuItem<String?>(value: p.id, child: Text('${p.fullName} · ${p.position ?? ''}')),
                ],
                onChanged: (v) => setState(() => _recipientId = v),
              ),
              if (_recipientId == null) ...[
                const SizedBox(height: AppSpacing.md),
                TextFormField(
                  controller: _recipientName,
                  decoration: const InputDecoration(labelText: 'Получатель (покупатель, чек, заказ)'),
                  validator: (v) => _type == MovementType.issue && _recipientId == null && (v ?? '').trim().isEmpty
                      ? 'Укажите получателя'
                      : null,
                ),
              ],
            ]),
          ),
        if (_type == MovementType.writeoff)
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Причина списания *', style: t.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final r in _writeoffReasons)
                  ActionChip(label: Text(r), onPressed: () => setState(() => _reason.text = r)),
              ]),
              const SizedBox(height: AppSpacing.sm),
              TextFormField(
                controller: _reason,
                decoration: const InputDecoration(labelText: 'Причина'),
                validator: (v) => _type == MovementType.writeoff && (v ?? '').trim().isEmpty ? 'Причина обязательна' : null,
              ),
            ]),
          ),
        if (_type == MovementType.ret)
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('Возврат по выдаче *', style: t.titleSmall),
              const SizedBox(height: AppSpacing.sm),
              if (_product == null)
                const Text('Сначала выберите товар')
              else if (_issues.isEmpty)
                const Text('Выдач этого товара со склада не найдено')
              else
                DropdownButtonFormField<int>(
                  key: ValueKey('ret-${_product?.id}-${_issues.length}'),
                  initialValue: _returnOf?.id,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Выдача'),
                  items: [
                    for (final m in _issues)
                      DropdownMenuItem(
                        value: m.id,
                        child: Text('№${m.id} · ${Fmt.date(m.createdAt)} · ${Fmt.qty(m.quantity)} · ${m.recipientName ?? ''}',
                            overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (id) => setState(() => _returnOf = _issues.firstWhere((m) => m.id == id)),
                  validator: (v) => _type == MovementType.ret && v == null ? 'Выберите выдачу' : null,
                ),
            ]),
          ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextFormField(controller: _comment, decoration: const InputDecoration(labelText: 'Комментарий / основание')),
            const SizedBox(height: AppSpacing.md),
            Row(children: [
              OutlinedButton.icon(
                onPressed: _uploading ? null : _attach,
                icon: _uploading
                    ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.attach_file_rounded),
                label: Text(_type == MovementType.receipt ? 'Фото накладной' : 'Прикрепить фото'),
              ),
              const SizedBox(width: AppSpacing.md),
              if (_attachmentPath != null)
                Expanded(
                  child: Row(children: [
                    const Icon(Icons.check_circle, color: AppColors.success, size: 18),
                    const SizedBox(width: 4),
                    Expanded(child: Text(_attachmentPath!.split('/').last, overflow: TextOverflow.ellipsis)),
                    IconButton(onPressed: () => setState(() => _attachmentPath = null), icon: const Icon(Icons.close, size: 18)),
                  ]),
                ),
            ]),
          ]),
        ),
        const SizedBox(height: AppSpacing.xl),
        FilledButton.icon(
          onPressed: sending ? null : () => _submit(),
          icon: sending
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(movementIcon(_type)),
          label: Text(sending ? 'Проводим…' : 'Провести: ${_type.title.toLowerCase()}'),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text('Операция выполняется атомарно на сервере (RPC). Отрицательные остатки запрещены.',
            style: t.bodySmall, textAlign: TextAlign.center),
      ]),
    );
  }
}
