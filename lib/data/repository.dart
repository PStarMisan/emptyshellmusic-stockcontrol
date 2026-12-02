import 'dart:async';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config.dart';
import '../core/errors.dart';
import 'models.dart';

/// Доступ к данным Supabase. Все складские изменения — только через RPC.
class Repository {
  Repository(this.db);
  final SupabaseClient db;

  static const _timeout = Duration(seconds: 20);
  static const productFields =
      'id, sku, barcode, name, brand, description, category_id, unit, sale_price, min_stock, safety_stock, '
      'consumption, is_digital, image_path, is_active, specs, weight_kg, dimensions_cm, country, warranty_months';
  static const productShort = 'id, sku, barcode, name, brand, unit, image_path, category_id, is_digital';
  static const balanceFields = 'id, product_id, warehouse_id, quantity, min_quantity, location, version, updated_at';

  /// Единая обёртка: таймаут + перевод ошибок в понятные AppError
  Future<T> _run<T>(Future<T> Function() body) async {
    try {
      return await body().timeout(_timeout);
    } catch (e) {
      throw AppError.from(e);
    }
  }

  List<Map<String, dynamic>> _rows(Object? data) =>
      (data as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();

  String _like(String s) => s.replaceAll(RegExp(r'[%,()*\\]'), ' ').trim();

  // ------------------------------------------------------------------ Auth
  Future<void> signIn(String email, String password) => _run(() async {
        await db.auth.signInWithPassword(email: email.trim(), password: password);
      });

  Future<void> signUp(String email, String password, String fullName) => _run(() async {
        await db.auth.signUp(email: email.trim(), password: password, data: {'full_name': fullName.trim()});
      });

  Future<void> signOut() => _run(() => db.auth.signOut());

  // ------------------------------------------------------------------ Справочники
  Future<Profile?> profile(String userId) => _run(() async {
        final r = await db.from('profiles').select('*, warehouse_access(warehouse_id)').eq('id', userId).maybeSingle();
        return r == null ? null : Profile.fromJson(r);
      });

  Future<List<Profile>> profiles() => _run(() async {
        final r = await db.from('profiles').select('*, warehouse_access(warehouse_id)').order('role').order('full_name');
        return _rows(r).map(Profile.fromJson).toList();
      });

  Future<List<Warehouse>> warehouses() => _run(() async {
        final r = await db.from('warehouses').select().order('code');
        return _rows(r).map(Warehouse.fromJson).toList();
      });

  Future<List<Category>> categories() => _run(() async {
        final r = await db.from('categories').select().order('sort_order');
        return _rows(r).map(Category.fromJson).toList();
      });

  // ------------------------------------------------------------------ Каталог
  Future<List<Product>> products({String? search}) => _run(() async {
        var q = db.from('products').select('$productFields, categories(id, name, icon, color), stock_balances($balanceFields)');
        final s = _like(search ?? '');
        if (s.isNotEmpty) {
          q = q.or('name.ilike.%$s%,sku.ilike.%$s%,barcode.ilike.%$s%,brand.ilike.%$s%');
        }
        final r = await q.eq('is_active', true).order('name');
        return _rows(r).map(Product.fromJson).toList();
      });

  Future<Product?> product(String id) => _run(() async {
        final r = await db
            .from('products')
            .select('$productFields, categories(id, name, icon, color), stock_balances($balanceFields), '
                'product_images(id, path, caption, sort_order)')
            .eq('id', id)
            .maybeSingle();
        return r == null ? null : Product.fromJson(r);
      });

  /// Поиск по штрихкоду или артикулу (для сканера)
  Future<Product?> productByCode(String code) => _run(() async {
        final c = _like(code);
        if (c.isEmpty) return null;
        final r = await db
            .from('products')
            .select('$productFields, categories(id, name, icon, color), stock_balances($balanceFields)')
            .or('barcode.eq.$c,sku.eq.${c.toUpperCase()}')
            .limit(1);
        final rows = _rows(r);
        return rows.isEmpty ? null : Product.fromJson(rows.first);
      });

  /// Закупочная цена: null, если нет прав (RLS) или цена не задана
  Future<double?> productCost(String productId) => _run(() async {
        final r = await db.from('product_costs').select('purchase_price').eq('product_id', productId).maybeSingle();
        final v = r?['purchase_price'];
        return v == null ? null : (v as num).toDouble();
      });

  Future<Map<String, double>> allCosts() => _run(() async {
        final r = await db.from('product_costs').select('product_id, purchase_price');
        return {for (final m in _rows(r)) m['product_id'] as String: (m['purchase_price'] as num).toDouble()};
      });

  Future<void> setProductCost(String productId, double price) => _run(() async {
        await db.from('product_costs').upsert({'product_id': productId, 'purchase_price': price});
      });

  Future<String> saveProduct(String? id, Map<String, dynamic> data) => _run(() async {
        if (id == null) {
          final r = await db.from('products').insert(data).select('id').single();
          return r['id'] as String;
        }
        await db.from('products').update(data).eq('id', id);
        return id;
      });

  /// Фото для витрины на главном экране (случайный порядок)
  Future<List<String>> showcaseImages({int limit = 18}) => _run(() async {
        final r = await db.from('products').select('image_path').not('image_path', 'is', null).eq('is_active', true).limit(60);
        final paths = _rows(r).map((m) => m['image_path'] as String).toList()..shuffle();
        return paths.take(limit).toList();
      });

  String productImageUrl(String path) => db.storage.from(AppConfig.productImagesBucket).getPublicUrl(path);

  Future<String> uploadProductImage(Product p, Uint8List bytes, String ext) => _run(() async {
        final path = 'products/${p.sku}-${DateTime.now().millisecondsSinceEpoch}.$ext';
        await db.storage.from(AppConfig.productImagesBucket).uploadBinary(path, bytes,
            fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : 'image/jpeg', upsert: true));
        await db.from('products').update({'image_path': path}).eq('id', p.id);
        return path;
      });

  /// Фото/накладная к операции — приватный бакет attachments
  Future<String> uploadAttachment(Uint8List bytes, String fileName) => _run(() async {
        final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : 'jpg';
        final now = DateTime.now();
        final path = 'operations/${now.year}-${now.month.toString().padLeft(2, '0')}/${now.millisecondsSinceEpoch}.$ext';
        final type = switch (ext) { 'png' => 'image/png', 'pdf' => 'application/pdf', _ => 'image/jpeg' };
        await db.storage.from(AppConfig.attachmentsBucket).uploadBinary(path, bytes,
            fileOptions: FileOptions(contentType: type));
        return path;
      });

  Future<String> attachmentUrl(String path) =>
      _run(() => db.storage.from(AppConfig.attachmentsBucket).createSignedUrl(path, 3600));

  Future<void> setBalanceSettings(String productId, String warehouseId, double min, String? location) =>
      _run(() async {
        await db.rpc('set_balance_settings', params: {
          'p_product_id': productId,
          'p_warehouse_id': warehouseId,
          'p_min_quantity': min,
          'p_location': location,
        });
      });

  // ------------------------------------------------------------------ Движения
  static const movementSelect =
      '*, products($productShort), author:profiles!stock_movements_created_by_fkey(full_name)';

  Future<List<Movement>> movements({
    String? productId,
    String? warehouseId,
    String? type,
    String? recipientId,
    DateTime? from,
    int limit = 100,
  }) =>
      _run(() async {
        var q = db.from('stock_movements').select(movementSelect);
        if (productId != null) q = q.eq('product_id', productId);
        if (warehouseId != null) q = q.or('warehouse_id.eq.$warehouseId,to_warehouse_id.eq.$warehouseId');
        if (type != null) q = q.eq('type', type);
        if (recipientId != null) q = q.eq('recipient_id', recipientId);
        if (from != null) q = q.gte('created_at', from.toUtc().toIso8601String());
        final r = await q.order('created_at', ascending: false).order('id', ascending: false).limit(limit);
        return _rows(r).map(Movement.fromJson).toList();
      });

  /// Выдачи товара (для оформления возврата)
  Future<List<Movement>> issuesForReturn(String productId, String warehouseId) =>
      movements(productId: productId, type: 'issue', limit: 30)
          .then((l) => l.where((m) => m.warehouseId == warehouseId).toList());

  Future<OperationResult> stockOperation({
    required String operationId,
    required String type,
    required String productId,
    required String warehouseId,
    required double quantity,
    String? toWarehouseId,
    String? recipientId,
    String? recipientName,
    String? reason,
    int? returnOf,
    String? attachmentPath,
    String? comment,
  }) =>
      _run(() async {
        final r = await db.rpc('stock_operation', params: {
          'p_operation_id': operationId,
          'p_type': type,
          'p_product_id': productId,
          'p_warehouse_id': warehouseId,
          'p_quantity': quantity,
          'p_to_warehouse_id': toWarehouseId,
          'p_recipient_id': recipientId,
          'p_recipient_name': recipientName,
          'p_reason': reason,
          'p_return_of': returnOf,
          'p_attachment_path': attachmentPath,
          'p_comment': comment,
        });
        return OperationResult.fromJson(r);
      });

  // ------------------------------------------------------------------ Аналитика
  Future<Kpi> kpi(String? warehouseId) => _run(() async {
        final r = await db.rpc('dashboard_kpi', params: {'p_warehouse_id': warehouseId});
        return Kpi.fromJson(Map<String, dynamic>.from(r as Map));
      });

  Future<List<ChartPoint>> chart(String? warehouseId, int days) => _run(() async {
        final r = await db.rpc('movement_chart', params: {'p_warehouse_id': warehouseId, 'p_days': days});
        return _rows(r).map(ChartPoint.fromJson).toList();
      });

  Future<List<CategoryShare>> categoryShares(String? warehouseId, int days) => _run(() async {
        final r = await db.rpc('consumption_by_category', params: {'p_warehouse_id': warehouseId, 'p_days': days});
        return _rows(r).map(CategoryShare.fromJson).toList();
      });

  Future<List<Recommendation>> recommendations({String? warehouseId, int period = 7, bool onlyNeeded = true}) =>
      _run(() async {
        final r = await db.rpc('purchase_recommendations', params: {
          'p_warehouse_id': warehouseId,
          'p_period': period,
          'p_only_needed': onlyNeeded,
        });
        return _rows(r).map(Recommendation.fromJson).toList();
      });

  // ------------------------------------------------------------------ Поставщики и закупки
  Future<List<Supplier>> suppliers() => _run(() async {
        final r = await db.from('suppliers').select().order('name');
        return _rows(r).map(Supplier.fromJson).toList();
      });

  Future<void> saveSupplier(String? id, Map<String, dynamic> data) => _run(() async {
        if (id == null) {
          await db.from('suppliers').insert(data);
        } else {
          await db.from('suppliers').update(data).eq('id', id);
        }
      });

  static const orderSelect =
      '*, suppliers(id, name, city, lat, lng, lead_time_days, address), purchase_items(*, products($productShort))';

  Future<List<PurchaseOrder>> purchaseOrders({String? status}) => _run(() async {
        var q = db.from('purchase_orders').select(orderSelect);
        if (status != null) q = q.eq('status', status);
        final r = await q.order('created_at', ascending: false);
        return _rows(r).map(PurchaseOrder.fromJson).toList();
      });

  Future<PurchaseOrder?> purchaseOrder(String id) => _run(() async {
        final r = await db.from('purchase_orders').select(orderSelect).eq('id', id).maybeSingle();
        return r == null ? null : PurchaseOrder.fromJson(r);
      });

  Future<String> createPurchaseOrder({
    required String supplierId,
    required String warehouseId,
    required DateTime? expectedDate,
    required List<Map<String, dynamic>> items,
    String? comment,
    bool submit = false,
  }) =>
      _run(() async {
        final r = await db.rpc('create_purchase_order', params: {
          'p_supplier_id': supplierId,
          'p_warehouse_id': warehouseId,
          'p_expected_date': expectedDate?.toIso8601String().substring(0, 10),
          'p_items': items,
          'p_comment': comment,
          'p_submit': submit,
        });
        return r as String;
      });

  Future<void> setPurchaseStatus(String orderId, String status) =>
      _run(() => db.rpc('set_purchase_order_status', params: {'p_order_id': orderId, 'p_status': status}));

  Future<List<PurchaseItem>> receivableItems(String orderId) => _run(() async {
        final r = await db.rpc('get_receivable_items', params: {'p_order_id': orderId});
        return _rows(r).map(PurchaseItem.fromJson).toList();
      });

  Future<Map<String, dynamic>> receivePurchase({
    required String operationId,
    required String orderId,
    required Map<String, double> quantities,
    String? attachmentPath,
    String? comment,
  }) =>
      _run(() async {
        final r = await db.rpc('receive_purchase', params: {
          'p_operation_id': operationId,
          'p_order_id': orderId,
          'p_items': [
            for (final e in quantities.entries)
              if (e.value > 0) {'item_id': e.key, 'quantity': e.value}
          ],
          'p_attachment_path': attachmentPath,
          'p_comment': comment,
        });
        return Map<String, dynamic>.from(r as Map);
      });

  // ------------------------------------------------------------------ Заявки
  static const requestSelect =
      '*, employee:profiles!requests_employee_id_fkey(full_name), request_items(*, products($productShort))';

  Future<List<StockRequest>> requests({String? employeeId, String? status}) => _run(() async {
        var q = db.from('requests').select(requestSelect);
        if (employeeId != null) q = q.eq('employee_id', employeeId);
        if (status != null) q = q.eq('status', status);
        final r = await q.order('created_at', ascending: false);
        return _rows(r).map(StockRequest.fromJson).toList();
      });

  Future<StockRequest?> request(String id) => _run(() async {
        final r = await db.from('requests').select(requestSelect).eq('id', id).maybeSingle();
        return r == null ? null : StockRequest.fromJson(r);
      });

  Future<String> createRequest(String warehouseId, List<Map<String, dynamic>> items, String? comment) =>
      _run(() async {
        final r = await db.rpc('create_request', params: {
          'p_warehouse_id': warehouseId,
          'p_items': items,
          'p_comment': comment,
        });
        return r as String;
      });

  Future<void> decideRequest(String id, bool approve, String? reason) => _run(() =>
      db.rpc('decide_request', params: {'p_request_id': id, 'p_approve': approve, 'p_reason': reason}));

  Future<bool> issueRequest(String operationId, String id) => _run(() async {
        final r = await db.rpc('issue_request', params: {'p_operation_id': operationId, 'p_request_id': id});
        return (r as Map)['duplicate'] == true;
      });

  // ------------------------------------------------------------------ Инвентаризация
  Future<List<InventorySession>> inventories() => _run(() async {
        final r = await db
            .from('inventory_sessions')
            .select('*, author:profiles!inventory_sessions_created_by_fkey(full_name), '
                'inventory_items(id, product_id, expected_qty, actual_qty, balance_version)')
            .order('created_at', ascending: false);
        return _rows(r).map(InventorySession.fromJson).toList();
      });

  Future<InventorySession?> inventory(String id) => _run(() async {
        final r = await db
            .from('inventory_sessions')
            .select('*, author:profiles!inventory_sessions_created_by_fkey(full_name), '
                'inventory_items(*, products($productShort))')
            .eq('id', id)
            .maybeSingle();
        if (r == null) return null;
        final s = InventorySession.fromJson(r);
        s.items.sort((a, b) => (a.product?.name ?? '').compareTo(b.product?.name ?? ''));
        return s;
      });

  Future<String> createInventory(String warehouseId, List<String>? productIds, String? comment) =>
      _run(() async {
        final r = await db.rpc('create_inventory_session', params: {
          'p_warehouse_id': warehouseId,
          'p_product_ids': productIds,
          'p_comment': comment,
        });
        return r as String;
      });

  Future<void> saveCount(String itemId, double actual) =>
      _run(() => db.rpc('save_inventory_count', params: {'p_item_id': itemId, 'p_actual': actual}));

  Future<void> refreshInventoryItem(String itemId) =>
      _run(() => db.rpc('refresh_inventory_item', params: {'p_item_id': itemId}));

  Future<void> submitInventory(String id) => _run(() => db.rpc('submit_inventory', params: {'p_session_id': id}));

  Future<Map<String, dynamic>> confirmInventory(String id) => _run(() async {
        final r = await db.rpc('confirm_inventory', params: {'p_session_id': id});
        return Map<String, dynamic>.from(r as Map);
      });

  Future<void> cancelInventory(String id) => _run(() => db.rpc('cancel_inventory', params: {'p_session_id': id}));

  // ------------------------------------------------------------------ Администрирование
  Future<void> adminUpdateUser(String userId, String role, bool active, String? fullName, String? position) =>
      _run(() => db.rpc('admin_update_user', params: {
            'p_user_id': userId,
            'p_role': role,
            'p_is_active': active,
            'p_full_name': fullName,
            'p_position': position,
          }));

  Future<void> setWarehouseAccess(String userId, List<String> warehouseIds) => _run(() =>
      db.rpc('admin_set_warehouse_access', params: {'p_user_id': userId, 'p_warehouse_ids': warehouseIds}));

  Future<void> saveWarehouse(String? id, Map<String, dynamic> data) => _run(() async {
        if (id == null) {
          await db.from('warehouses').insert(data);
        } else {
          await db.from('warehouses').update(data).eq('id', id);
        }
      });

  /// Свой профиль: имя и телефон. Должность меняет только руководитель (проверяет триггер в БД).
  Future<void> updateOwnProfile(String id, {required String fullName, String? phone}) => _run(() async {
        await db.from('profiles').update({'full_name': fullName, 'phone': phone}).eq('id', id);
      });

  /// Руководитель: должность и дата приёма сотрудника
  Future<void> setPosition(String userId, String? position, DateTime? hiredAt) => _run(() async {
        await db.from('profiles').update({
          'position': (position ?? '').trim().isEmpty ? null : position!.trim(),
          'hired_at': hiredAt?.toIso8601String().substring(0, 10),
        }).eq('id', userId);
      });

  /// Аватарка: загрузка в avatars/{uid}/... (политика Storage пускает только в свою папку)
  Future<String> uploadAvatar(String userId, Uint8List bytes, String ext) => _run(() async {
        final path = '$userId/avatar-${DateTime.now().millisecondsSinceEpoch}.$ext';
        await db.storage.from(AppConfig.avatarsBucket).uploadBinary(path, bytes,
            fileOptions: FileOptions(contentType: ext == 'png' ? 'image/png' : 'image/jpeg', upsert: true));
        final url = db.storage.from(AppConfig.avatarsBucket).getPublicUrl(path);
        await db.from('profiles').update({'avatar_url': url}).eq('id', userId);
        return url;
      });

  Future<void> removeAvatar(String userId) => _run(() async {
        await db.from('profiles').update({'avatar_url': null}).eq('id', userId);
      });
}
