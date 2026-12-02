// Модели данных. Все поля читаются из JSON Supabase (PostgREST).

double _d(Object? v) => v == null ? 0 : (v is num ? v.toDouble() : double.tryParse(v.toString()) ?? 0);
double? _dn(Object? v) => v == null ? null : _d(v);
DateTime? _dt(Object? v) => v == null ? null : DateTime.tryParse(v.toString());
String? _s(Object? v) => v?.toString();
Map<String, dynamic>? _m(Object? v) => v is Map ? Map<String, dynamic>.from(v) : null;

enum UserRole { manager, storekeeper, buyer, employee }

extension UserRoleX on UserRole {
  String get title => switch (this) {
        UserRole.manager => 'Руководитель',
        UserRole.storekeeper => 'Кладовщик',
        UserRole.buyer => 'Снабженец',
        UserRole.employee => 'Сотрудник',
      };
  static UserRole parse(String? s) =>
      UserRole.values.firstWhere((r) => r.name == s, orElse: () => UserRole.employee);
}

class Profile {
  final String id, email, fullName;
  final UserRole role;
  final String? position, phone, avatarUrl;
  final DateTime? hiredAt;
  final bool isActive;
  final List<String> warehouseIds;
  const Profile({
    required this.id,
    required this.email,
    required this.fullName,
    required this.role,
    this.position,
    this.phone,
    this.avatarUrl,
    this.hiredAt,
    this.isActive = true,
    this.warehouseIds = const [],
  });

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] as String,
        email: _s(j['email']) ?? '',
        fullName: _s(j['full_name']) ?? '',
        role: UserRoleX.parse(_s(j['role'])),
        position: _s(j['position']),
        phone: _s(j['phone']),
        avatarUrl: _s(j['avatar_url']),
        hiredAt: _dt(j['hired_at']),
        isActive: j['is_active'] != false,
        warehouseIds: ((j['warehouse_access'] as List?) ?? const [])
            .map((e) => (e as Map)['warehouse_id'].toString())
            .toList(),
      );

  /// Сколько дней сотрудник в команде (null — дата приёма не задана)
  int? get daysInTeam => hiredAt == null ? null : DateTime.now().difference(hiredAt!).inDays;

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return email.isEmpty ? '?' : email[0].toUpperCase();
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }
}

class Warehouse {
  final String id, code, name;
  final String? address, description;
  final double? lat, lng;
  final bool isActive;
  const Warehouse({
    required this.id,
    required this.code,
    required this.name,
    this.address,
    this.description,
    this.lat,
    this.lng,
    this.isActive = true,
  });
  factory Warehouse.fromJson(Map<String, dynamic> j) => Warehouse(
        id: j['id'] as String,
        code: _s(j['code']) ?? '',
        name: _s(j['name']) ?? '',
        address: _s(j['address']),
        description: _s(j['description']),
        lat: _dn(j['lat']),
        lng: _dn(j['lng']),
        isActive: j['is_active'] != false,
      );
  bool get hasGeo => lat != null && lng != null;
}

class Category {
  final String id, name, icon, color;
  const Category({required this.id, required this.name, required this.icon, required this.color});
  factory Category.fromJson(Map<String, dynamic> j) => Category(
        id: j['id'] as String,
        name: _s(j['name']) ?? '',
        icon: _s(j['icon']) ?? 'music_note',
        color: _s(j['color']) ?? '#7C3AED',
      );
}

class Product {
  final String id, sku, barcode, name, unit, categoryId;
  final String? brand, description, imagePath;
  final String? dimensions, country;
  final double? weightKg;
  final int? warrantyMonths;
  final List<SpecEntry> specs;
  final List<ProductImage> images;
  final double salePrice, minStock, safetyStock;
  final String consumption;
  final bool isDigital, isActive;
  final Category? category;
  final List<Balance> balances;
  const Product({
    required this.id,
    required this.sku,
    required this.barcode,
    required this.name,
    required this.unit,
    required this.categoryId,
    this.brand,
    this.description,
    this.imagePath,
    this.dimensions,
    this.country,
    this.weightKg,
    this.warrantyMonths,
    this.specs = const [],
    this.images = const [],
    this.salePrice = 0,
    this.minStock = 0,
    this.safetyStock = 0,
    this.consumption = 'medium',
    this.isDigital = false,
    this.isActive = true,
    this.category,
    this.balances = const [],
  });

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        id: j['id'] as String,
        sku: _s(j['sku']) ?? '',
        barcode: _s(j['barcode']) ?? '',
        name: _s(j['name']) ?? '',
        unit: _s(j['unit']) ?? 'pcs',
        categoryId: _s(j['category_id']) ?? '',
        brand: _s(j['brand']),
        description: _s(j['description']),
        imagePath: _s(j['image_path']),
        dimensions: _s(j['dimensions_cm']),
        country: _s(j['country']),
        weightKg: _dn(j['weight_kg']),
        warrantyMonths: (j['warranty_months'] as num?)?.toInt(),
        specs: ((j['specs'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => SpecEntry(_s(e['k']) ?? '', _s(e['v']) ?? ''))
            .toList(),
        images: (((j['product_images'] as List?) ?? const [])
                .map((e) => ProductImage.fromJson(Map<String, dynamic>.from(e as Map)))
                .toList())
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder)),
        salePrice: _d(j['sale_price']),
        minStock: _d(j['min_stock']),
        safetyStock: _d(j['safety_stock']),
        consumption: _s(j['consumption']) ?? 'medium',
        isDigital: j['is_digital'] == true,
        isActive: j['is_active'] != false,
        category: _m(j['categories']) == null ? null : Category.fromJson(_m(j['categories'])!),
        balances: ((j['stock_balances'] as List?) ?? const [])
            .map((e) => Balance.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );

  double get totalStock => balances.fold(0, (s, b) => s + b.quantity);
  double get totalMin => balances.fold(0, (s, b) => s + b.minQuantity);
  StockLevel get level => balances.isEmpty
      ? StockLevel.none
      : totalStock <= 0
          ? StockLevel.out
          : balances.any((b) => b.quantity < b.minQuantity)
              ? StockLevel.low
              : StockLevel.ok;
  String get displayName => brand == null || brand!.isEmpty ? name : '$brand $name';

  /// Пути всех фото: галерея, а если её нет — основное фото
  List<String> get galleryPaths {
    final g = images.map((i) => i.path).toList();
    if (g.isEmpty && imagePath != null && imagePath!.isNotEmpty) g.add(imagePath!);
    return g;
  }
}

/// Строка характеристики товара («Мензура» — «650 мм»)
class SpecEntry {
  final String key, value;
  const SpecEntry(this.key, this.value);
}

class ProductImage {
  final String id, path;
  final String? caption;
  final int sortOrder;
  const ProductImage({required this.id, required this.path, this.caption, this.sortOrder = 0});
  factory ProductImage.fromJson(Map<String, dynamic> j) => ProductImage(
        id: _s(j['id']) ?? '',
        path: _s(j['path']) ?? '',
        caption: _s(j['caption']),
        sortOrder: (j['sort_order'] as num?)?.toInt() ?? 0,
      );
}

enum StockLevel { ok, low, out, none }

class Balance {
  final String id, productId, warehouseId;
  final double quantity, minQuantity;
  final String? location;
  final int version;
  final DateTime? updatedAt;
  final Product? product;
  const Balance({
    required this.id,
    required this.productId,
    required this.warehouseId,
    required this.quantity,
    required this.minQuantity,
    this.location,
    this.version = 0,
    this.updatedAt,
    this.product,
  });
  factory Balance.fromJson(Map<String, dynamic> j) => Balance(
        id: _s(j['id']) ?? '',
        productId: _s(j['product_id']) ?? '',
        warehouseId: _s(j['warehouse_id']) ?? '',
        quantity: _d(j['quantity']),
        minQuantity: _d(j['min_quantity']),
        location: _s(j['location']),
        version: (j['version'] as num?)?.toInt() ?? 0,
        updatedAt: _dt(j['updated_at']),
        product: _m(j['products']) == null ? null : Product.fromJson(_m(j['products'])!),
      );
  bool get isLow => quantity > 0 && quantity < minQuantity;
  bool get isOut => quantity <= 0;
}

enum MovementType { receipt, issue, writeoff, ret, transfer, adjustment }

extension MovementTypeX on MovementType {
  String get code => this == MovementType.ret ? 'return' : name;
  String get title => switch (this) {
        MovementType.receipt => 'Поступление',
        MovementType.issue => 'Выдача',
        MovementType.writeoff => 'Списание',
        MovementType.ret => 'Возврат',
        MovementType.transfer => 'Перемещение',
        MovementType.adjustment => 'Корректировка',
      };
  static MovementType parse(String? s) => s == 'return'
      ? MovementType.ret
      : MovementType.values.firstWhere((t) => t.name == s, orElse: () => MovementType.receipt);
}

class Movement {
  final int id;
  final String operationId, productId, warehouseId;
  final MovementType type;
  final String? toWarehouseId, recipientId, recipientName, reason, comment, attachmentPath, requestId;
  final double quantity;
  final int direction;
  final double? balanceAfter;
  final int? returnOf;
  final DateTime createdAt;
  final String? createdBy;
  final Product? product;
  final String? authorName;
  const Movement({
    required this.id,
    required this.operationId,
    required this.productId,
    required this.warehouseId,
    required this.type,
    required this.quantity,
    required this.createdAt,
    this.direction = 1,
    this.toWarehouseId,
    this.recipientId,
    this.recipientName,
    this.reason,
    this.comment,
    this.attachmentPath,
    this.requestId,
    this.balanceAfter,
    this.returnOf,
    this.createdBy,
    this.product,
    this.authorName,
  });
  factory Movement.fromJson(Map<String, dynamic> j) => Movement(
        id: (j['id'] as num).toInt(),
        operationId: _s(j['operation_id']) ?? '',
        productId: _s(j['product_id']) ?? '',
        warehouseId: _s(j['warehouse_id']) ?? '',
        type: MovementTypeX.parse(_s(j['type'])),
        quantity: _d(j['quantity']),
        direction: (j['direction'] as num?)?.toInt() ?? 1,
        toWarehouseId: _s(j['to_warehouse_id']),
        recipientId: _s(j['recipient_id']),
        recipientName: _s(j['recipient_name']),
        reason: _s(j['reason']),
        comment: _s(j['comment']),
        attachmentPath: _s(j['attachment_path']),
        requestId: _s(j['request_id']),
        balanceAfter: _dn(j['balance_after']),
        returnOf: (j['return_of'] as num?)?.toInt(),
        createdAt: _dt(j['created_at']) ?? DateTime.now(),
        createdBy: _s(j['created_by']),
        product: _m(j['products']) == null ? null : Product.fromJson(_m(j['products'])!),
        authorName: _s(_m(j['author'])?['full_name']),
      );

  /// Знак изменения остатка на складе операции
  int get sign => switch (type) {
        MovementType.receipt || MovementType.ret => 1,
        MovementType.adjustment => direction,
        _ => -1,
      };
}

class Supplier {
  final String id, name;
  final String? contactPerson, phone, email, address, bin, notes, city;
  final double? lat, lng;
  final int leadTimeDays;
  final double? rating;
  final bool isActive;
  const Supplier({
    required this.id,
    required this.name,
    this.contactPerson,
    this.phone,
    this.email,
    this.address,
    this.bin,
    this.notes,
    this.city,
    this.lat,
    this.lng,
    this.leadTimeDays = 7,
    this.rating,
    this.isActive = true,
  });
  factory Supplier.fromJson(Map<String, dynamic> j) => Supplier(
        id: j['id'] as String,
        name: _s(j['name']) ?? '',
        contactPerson: _s(j['contact_person']),
        phone: _s(j['phone']),
        email: _s(j['email']),
        address: _s(j['address']),
        bin: _s(j['bin']),
        notes: _s(j['notes']),
        city: _s(j['city']),
        lat: _dn(j['lat']),
        lng: _dn(j['lng']),
        leadTimeDays: (j['lead_time_days'] as num?)?.toInt() ?? 7,
        rating: _dn(j['rating']),
        isActive: j['is_active'] != false,
      );
  Map<String, dynamic> toJson() => {
        'name': name,
        'contact_person': contactPerson,
        'phone': phone,
        'email': email,
        'address': address,
        'bin': bin,
        'notes': notes,
        'lead_time_days': leadTimeDays,
        'rating': rating,
      };
}

class PurchaseOrder {
  final String id, number, supplierId, warehouseId, status;
  final DateTime? expectedDate, orderedAt, closedAt;
  final DateTime createdAt;
  final String? comment, carrier, trackingNo;
  final String? supplierName;
  final Supplier? supplier;
  final List<PurchaseItem> items;
  const PurchaseOrder({
    required this.id,
    required this.number,
    required this.supplierId,
    required this.warehouseId,
    required this.status,
    required this.createdAt,
    this.expectedDate,
    this.orderedAt,
    this.closedAt,
    this.comment,
    this.carrier,
    this.trackingNo,
    this.supplierName,
    this.supplier,
    this.items = const [],
  });
  factory PurchaseOrder.fromJson(Map<String, dynamic> j) => PurchaseOrder(
        id: j['id'] as String,
        number: _s(j['number']) ?? '',
        supplierId: _s(j['supplier_id']) ?? '',
        warehouseId: _s(j['warehouse_id']) ?? '',
        status: _s(j['status']) ?? 'draft',
        createdAt: _dt(j['created_at']) ?? DateTime.now(),
        expectedDate: _dt(j['expected_date']),
        orderedAt: _dt(j['ordered_at']),
        closedAt: _dt(j['closed_at']),
        comment: _s(j['comment']),
        carrier: _s(j['carrier']),
        trackingNo: _s(j['tracking_no']),
        supplierName: _s(_m(j['suppliers'])?['name']),
        supplier: _m(j['suppliers'])?['id'] == null ? null : Supplier.fromJson(_m(j['suppliers'])!),
        items: ((j['purchase_items'] as List?) ?? const [])
            .map((e) => PurchaseItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
  double get total => items.fold(0, (s, i) => s + i.quantity * (i.price ?? 0));
  bool get canReceive => status == 'ordered' || status == 'partial';

  /// Поставка в пути: заказ отправлен и ещё не получен полностью
  bool get inTransit => canReceive;

  /// Прогресс доставки 0..1: от даты заказа до ожидаемой даты (для грузовика на карте)
  double get transitProgress {
    if (status == 'received') return 1;
    if (!inTransit) return 0;
    final start = orderedAt ?? createdAt;
    final end = expectedDate == null ? start.add(const Duration(days: 7)) : expectedDate!.add(const Duration(hours: 18));
    final total = end.difference(start).inMinutes;
    if (total <= 0) return 0.97;
    final done = DateTime.now().difference(start).inMinutes / total;
    return done.clamp(0.04, 0.97).toDouble();
  }

  /// Дней до прибытия (отрицательное — просрочено)
  int? get daysLeft {
    if (expectedDate == null) return null;
    final today = DateTime.now();
    return DateTime(expectedDate!.year, expectedDate!.month, expectedDate!.day)
        .difference(DateTime(today.year, today.month, today.day))
        .inDays;
  }

  static const statusTitles = {
    'draft': 'Черновик',
    'ordered': 'Заказано',
    'partial': 'Частично получено',
    'received': 'Получено',
    'cancelled': 'Отменено',
  };
  String get statusTitle => statusTitles[status] ?? status;
}

class PurchaseItem {
  final String id, productId;
  final double quantity, receivedQuantity;
  final double? price;
  final Product? product;
  final String? sku, name, unit;
  const PurchaseItem({
    required this.id,
    required this.productId,
    required this.quantity,
    required this.receivedQuantity,
    this.price,
    this.product,
    this.sku,
    this.name,
    this.unit,
  });
  factory PurchaseItem.fromJson(Map<String, dynamic> j) {
    final p = _m(j['products']) == null ? null : Product.fromJson(_m(j['products'])!);
    return PurchaseItem(
      id: _s(j['id']) ?? _s(j['item_id']) ?? '',
      productId: _s(j['product_id']) ?? '',
      quantity: _d(j['quantity']),
      receivedQuantity: _d(j['received_quantity']),
      price: _dn(j['price']),
      product: p,
      sku: _s(j['sku']) ?? p?.sku,
      name: _s(j['name']) ?? p?.displayName,
      unit: _s(j['unit']) ?? p?.unit,
    );
  }
  double get remaining => quantity - receivedQuantity;
}

class StockRequest {
  final String id, number, employeeId, warehouseId, status;
  final String? comment, rejectReason, employeeName;
  final DateTime createdAt;
  final DateTime? decidedAt, issuedAt;
  final List<RequestItem> items;
  const StockRequest({
    required this.id,
    required this.number,
    required this.employeeId,
    required this.warehouseId,
    required this.status,
    required this.createdAt,
    this.comment,
    this.rejectReason,
    this.employeeName,
    this.decidedAt,
    this.issuedAt,
    this.items = const [],
  });
  factory StockRequest.fromJson(Map<String, dynamic> j) => StockRequest(
        id: j['id'] as String,
        number: _s(j['number']) ?? '',
        employeeId: _s(j['employee_id']) ?? '',
        warehouseId: _s(j['warehouse_id']) ?? '',
        status: _s(j['status']) ?? 'new',
        createdAt: _dt(j['created_at']) ?? DateTime.now(),
        comment: _s(j['comment']),
        rejectReason: _s(j['reject_reason']),
        employeeName: _s(_m(j['employee'])?['full_name']),
        decidedAt: _dt(j['decided_at']),
        issuedAt: _dt(j['issued_at']),
        items: ((j['request_items'] as List?) ?? const [])
            .map((e) => RequestItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
  static const statusTitles = {'new': 'Новая', 'approved': 'Одобрена', 'rejected': 'Отклонена', 'issued': 'Выдана'};
  String get statusTitle => statusTitles[status] ?? status;
}

class RequestItem {
  final String id, productId;
  final double quantity;
  final Product? product;
  const RequestItem({required this.id, required this.productId, required this.quantity, this.product});
  factory RequestItem.fromJson(Map<String, dynamic> j) => RequestItem(
        id: _s(j['id']) ?? '',
        productId: _s(j['product_id']) ?? '',
        quantity: _d(j['quantity']),
        product: _m(j['products']) == null ? null : Product.fromJson(_m(j['products'])!),
      );
}

class InventorySession {
  final String id, number, warehouseId, status;
  final String? comment, createdByName;
  final DateTime createdAt;
  final DateTime? submittedAt, confirmedAt;
  final List<InventoryItem> items;
  final int itemCount;
  const InventorySession({
    required this.id,
    required this.number,
    required this.warehouseId,
    required this.status,
    required this.createdAt,
    this.comment,
    this.createdByName,
    this.submittedAt,
    this.confirmedAt,
    this.items = const [],
    this.itemCount = 0,
  });
  factory InventorySession.fromJson(Map<String, dynamic> j) {
    final items = ((j['inventory_items'] as List?) ?? const [])
        .map((e) => InventoryItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return InventorySession(
      id: j['id'] as String,
      number: _s(j['number']) ?? '',
      warehouseId: _s(j['warehouse_id']) ?? '',
      status: _s(j['status']) ?? 'draft',
      createdAt: _dt(j['created_at']) ?? DateTime.now(),
      comment: _s(j['comment']),
      createdByName: _s(_m(j['author'])?['full_name']),
      submittedAt: _dt(j['submitted_at']),
      confirmedAt: _dt(j['confirmed_at']),
      items: items,
      itemCount: items.length,
    );
  }
  static const statusTitles = {
    'draft': 'Пересчёт',
    'submitted': 'На подтверждении',
    'confirmed': 'Подтверждена',
    'cancelled': 'Отменена',
  };
  String get statusTitle => statusTitles[status] ?? status;
  int get counted => items.where((i) => i.actualQty != null).length;
  int get surplus => items.where((i) => i.difference > 0).length;
  int get shortage => items.where((i) => i.difference < 0).length;
}

class InventoryItem {
  final String id, productId;
  final double expectedQty;
  final double? actualQty;
  final int balanceVersion;
  final Product? product;
  const InventoryItem({
    required this.id,
    required this.productId,
    required this.expectedQty,
    this.actualQty,
    this.balanceVersion = 0,
    this.product,
  });
  factory InventoryItem.fromJson(Map<String, dynamic> j) => InventoryItem(
        id: _s(j['id']) ?? '',
        productId: _s(j['product_id']) ?? '',
        expectedQty: _d(j['expected_qty']),
        actualQty: _dn(j['actual_qty']),
        balanceVersion: (j['balance_version'] as num?)?.toInt() ?? 0,
        product: _m(j['products']) == null ? null : Product.fromJson(_m(j['products'])!),
      );
  double get difference => (actualQty ?? expectedQty) - expectedQty;
}

class Recommendation {
  final String productId, sku, name, unit, categoryName, consumption;
  final String? imagePath;
  final double stock, minQuantity, avgDaily, safetyStock, expectedIn, recommended;
  final double? lastPrice;
  const Recommendation({
    required this.productId,
    required this.sku,
    required this.name,
    required this.unit,
    required this.categoryName,
    required this.consumption,
    this.imagePath,
    required this.stock,
    required this.minQuantity,
    required this.avgDaily,
    required this.safetyStock,
    required this.expectedIn,
    required this.recommended,
    this.lastPrice,
  });
  factory Recommendation.fromJson(Map<String, dynamic> j) => Recommendation(
        productId: _s(j['product_id']) ?? '',
        sku: _s(j['sku']) ?? '',
        name: _s(j['name']) ?? '',
        unit: _s(j['unit']) ?? 'pcs',
        categoryName: _s(j['category_name']) ?? '',
        consumption: _s(j['consumption']) ?? 'medium',
        imagePath: _s(j['image_path']),
        stock: _d(j['stock']),
        minQuantity: _d(j['min_quantity']),
        avgDaily: _d(j['avg_daily']),
        safetyStock: _d(j['safety_stock']),
        expectedIn: _d(j['expected_in']),
        recommended: _d(j['recommended']),
        lastPrice: _dn(j['last_price']),
      );
  double get cost => recommended * (lastPrice ?? 0);
}

class Kpi {
  final double stockValue, retailValue;
  final int positions, deficit, outOfStock, movementsToday, pendingRequests, openOrders, pendingInventories;
  const Kpi({
    this.stockValue = 0,
    this.retailValue = 0,
    this.positions = 0,
    this.deficit = 0,
    this.outOfStock = 0,
    this.movementsToday = 0,
    this.pendingRequests = 0,
    this.openOrders = 0,
    this.pendingInventories = 0,
  });
  factory Kpi.fromJson(Map<String, dynamic> j) {
    int i(String k) => (j[k] as num?)?.toInt() ?? 0;
    return Kpi(
      stockValue: _d(j['stock_value']),
      retailValue: _d(j['retail_value']),
      positions: i('positions'),
      deficit: i('deficit'),
      outOfStock: i('out_of_stock'),
      movementsToday: i('movements_today'),
      pendingRequests: i('pending_requests'),
      openOrders: i('open_orders'),
      pendingInventories: i('pending_inventories'),
    );
  }
}

class ChartPoint {
  final DateTime day;
  final double incoming, outgoing;
  final int operations;
  const ChartPoint(this.day, this.incoming, this.outgoing, this.operations);
  factory ChartPoint.fromJson(Map<String, dynamic> j) => ChartPoint(
        _dt(j['day']) ?? DateTime.now(),
        _d(j['incoming']),
        _d(j['outgoing']),
        (j['operations'] as num?)?.toInt() ?? 0,
      );
}

class CategoryShare {
  final String name, color;
  final double quantity;
  final int operations;
  const CategoryShare(this.name, this.color, this.quantity, this.operations);
  factory CategoryShare.fromJson(Map<String, dynamic> j) => CategoryShare(
        _s(j['category_name']) ?? '',
        _s(j['color']) ?? '#7C3AED',
        _d(j['quantity']),
        (j['operations'] as num?)?.toInt() ?? 0,
      );
}

/// Результат складской RPC-операции
class OperationResult {
  final bool duplicate;
  final double? balanceAfter;
  final int? movementId;
  const OperationResult({required this.duplicate, this.balanceAfter, this.movementId});
  factory OperationResult.fromJson(Object? raw) {
    final j = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    return OperationResult(
      duplicate: j['duplicate'] == true,
      balanceAfter: _dn(j['balance_after']),
      movementId: (j['movement_id'] as num?)?.toInt(),
    );
  }
}
