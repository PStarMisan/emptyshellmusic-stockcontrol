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
}
