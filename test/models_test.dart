import 'package:empty_shell_music/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> product({required List<Map<String, dynamic>> balances}) => {
      'id': 'p1',
      'sku': 'ESM-ACC-001',
      'barcode': '2000010000005',
      'name': 'Струны EXL110',
      'brand': "D'Addario",
      'unit': 'set',
      'category_id': 'c1',
      'sale_price': '6100.00',
      'min_stock': 20,
      'categories': {'id': 'c1', 'name': 'Аксессуары', 'icon': 'cable', 'color': '#06B6D4'},
      'stock_balances': balances,
    };

void main() {
  test('товар: суммарный остаток и уровень наличия', () {
    final ok = Product.fromJson(product(balances: [
      {'id': 'b1', 'product_id': 'p1', 'warehouse_id': 'w1', 'quantity': '40.000', 'min_quantity': 20},
      {'id': 'b2', 'product_id': 'p1', 'warehouse_id': 'w2', 'quantity': 12, 'min_quantity': 10},
    ]));
    expect(ok.totalStock, 52);
    expect(ok.level, StockLevel.ok);
    expect(ok.displayName, "D'Addario Струны EXL110");
    expect(ok.category?.name, 'Аксессуары');
    expect(ok.salePrice, 6100);

    final low = Product.fromJson(product(balances: [
      {'id': 'b1', 'product_id': 'p1', 'warehouse_id': 'w1', 'quantity': 5, 'min_quantity': 20},
    ]));
    expect(low.level, StockLevel.low);

    final out = Product.fromJson(product(balances: [
      {'id': 'b1', 'product_id': 'p1', 'warehouse_id': 'w1', 'quantity': 0, 'min_quantity': 20},
    ]));
    expect(out.level, StockLevel.out);
    expect(Product.fromJson(product(balances: [])).level, StockLevel.none);
  });

  test('движение: тип return и знак изменения остатка', () {
    Movement m(String type, [int direction = 1]) => Movement.fromJson({
          'id': 1,
          'operation_id': 'op',
          'type': type,
          'product_id': 'p1',
          'warehouse_id': 'w1',
          'quantity': 3,
          'direction': direction,
          'created_at': '2026-12-01T10:00:00Z',
        });
    expect(m('return').type, MovementType.ret);
    expect(MovementType.ret.code, 'return');
    expect(m('receipt').sign, 1);
    expect(m('return').sign, 1);
    expect(m('issue').sign, -1);
    expect(m('writeoff').sign, -1);
    expect(m('transfer').sign, -1);
    expect(m('adjustment', -1).sign, -1);
    expect(m('adjustment', 1).sign, 1);
  });

  test('инвентаризация: разница факт − учёт', () {
    const a = InventoryItem(id: 'i1', productId: 'p1', expectedQty: 120, actualQty: 115);
    const b = InventoryItem(id: 'i2', productId: 'p2', expectedQty: 30, actualQty: 32);
    const c = InventoryItem(id: 'i3', productId: 'p3', expectedQty: 45);
    expect(a.difference, -5);
    expect(b.difference, 2);
    expect(c.difference, 0);
  });

  test('роль пользователя и результат RPC', () {
    expect(UserRoleX.parse('storekeeper'), UserRole.storekeeper);
    expect(UserRoleX.parse('hacker'), UserRole.employee);
    final r = OperationResult.fromJson({'duplicate': true, 'balance_after': '3.000', 'movement_id': 77});
    expect(r.duplicate, isTrue);
    expect(r.balanceAfter, 3);
    expect(r.movementId, 77);
  });

  test('товар: характеристики, вес и галерея из JSON', () {
    final p = Product.fromJson({
      'id': 'p1',
      'sku': 'ESM-GTR-001',
      'barcode': '2000010000000',
      'name': 'Акустическая гитара F310',
      'unit': 'pcs',
      'category_id': 'c1',
      'image_path': 'gallery/ESM-GTR-001-1.jpg',
      'weight_kg': '2.10',
      'dimensions_cm': '104 × 40 × 12',
      'country': 'Индонезия',
      'warranty_months': 24,
      'specs': [
        {'k': 'Мензура', 'v': '650 мм'},
        {'k': 'Количество ладов', 'v': '20'},
      ],
      'product_images': [
        {'id': 'i3', 'path': 'gallery/ESM-GTR-001-3.jpg', 'caption': 'На складе', 'sort_order': 3},
        {'id': 'i1', 'path': 'gallery/ESM-GTR-001-1.jpg', 'caption': 'Общий вид', 'sort_order': 1},
        {'id': 'i2', 'path': 'gallery/ESM-GTR-001-2.jpg', 'caption': 'Крупный план', 'sort_order': 2},
      ],
    });
    expect(p.weightKg, 2.1);
    expect(p.warrantyMonths, 24);
    expect(p.specs.first.key, 'Мензура');
    expect(p.specs.first.value, '650 мм');
    expect(p.galleryPaths, ['gallery/ESM-GTR-001-1.jpg', 'gallery/ESM-GTR-001-2.jpg', 'gallery/ESM-GTR-001-3.jpg']);
    expect(p.images.first.caption, 'Общий вид');
  });

  test('товар без галереи показывает основное фото', () {
    final p = Product.fromJson({'id': 'p2', 'image_path': 'products/x.png'});
    expect(p.galleryPaths, ['products/x.png']);
    expect(Product.fromJson({'id': 'p3'}).galleryPaths, isEmpty);
  });

  test('поставка в пути: прогресс грузовика и дни до прибытия', () {
    final now = DateTime.now();
    PurchaseOrder po(String status, {int orderedDaysAgo = 4, int expectedIn = 4}) => PurchaseOrder(
          id: 'o',
          number: 'PO-1',
          supplierId: 's',
          warehouseId: 'w',
          status: status,
          createdAt: now.subtract(Duration(days: orderedDaysAgo)),
          orderedAt: now.subtract(Duration(days: orderedDaysAgo)),
          expectedDate: DateTime(now.year, now.month, now.day).add(Duration(days: expectedIn)),
        );
    final half = po('ordered');
    expect(half.inTransit, isTrue);
    expect(half.transitProgress, inInclusiveRange(0.3, 0.7));
    expect(half.daysLeft, 4);
    expect(po('received').transitProgress, 1);
    expect(po('draft').transitProgress, 0);
    expect(po('ordered', orderedDaysAgo: 10, expectedIn: -3).transitProgress, 0.97);
    expect(po('partial', orderedDaysAgo: 10, expectedIn: -3).daysLeft, -3);
  });

  test('профиль: аватарка и стаж', () {
    final p = Profile.fromJson({
      'id': 'u1',
      'email': 'a@b.c',
      'full_name': 'Алия Жумабекова',
      'role': 'employee',
      'avatar_url': 'https://x/avatars/u1/a.jpg',
      'hired_at': DateTime.now().subtract(const Duration(days: 40)).toIso8601String().substring(0, 10),
    });
    expect(p.avatarUrl, endsWith('a.jpg'));
    expect(p.daysInTeam, inInclusiveRange(39, 41));
    expect(p.initials, 'АЖ');
  });
}
