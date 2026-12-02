import 'package:empty_shell_music/core/purchase_calc.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Рекомендация по закупке', () {
    test('пример из задания: 12×7 + 10 − 35 − 20 = 39', () {
      final r = PurchaseCalc.recommend(
        avgDaily: 12,
        periodDays: 7,
        safetyStock: 10,
        stock: 35,
        expected: 20,
        discrete: true,
      );
      expect(r, 39);
    });

    test('результат не бывает отрицательным', () {
      final r = PurchaseCalc.recommend(
          avgDaily: 1, periodDays: 7, safetyStock: 2, stock: 100, expected: 0, discrete: true);
      expect(r, 0);
    });

    test('штучные товары округляются вверх', () {
      final r = PurchaseCalc.recommend(
          avgDaily: 1.1, periodDays: 7, safetyStock: 0, stock: 0, expected: 0, discrete: true);
      expect(r, 8); // 7.7 → 8
    });

    test('дробные единицы (метры) не округляются до целого', () {
      final r = PurchaseCalc.recommend(
          avgDaily: 2.5, periodDays: 7, safetyStock: 10, stock: 20.25, expected: 0, discrete: false);
      expect(r, closeTo(7.25, 1e-9));
    });

    test('средний расход считается за 30 дней, включая дни без расхода', () {
      expect(PurchaseCalc.averageDaily(90), 3);
      expect(PurchaseCalc.averageDaily(0), 0);
    });

    test('ожидаемое поступление уменьшает рекомендацию', () {
      final without = PurchaseCalc.recommend(
          avgDaily: 5, periodDays: 7, safetyStock: 5, stock: 10, expected: 0, discrete: true);
      final withExpected = PurchaseCalc.recommend(
          avgDaily: 5, periodDays: 7, safetyStock: 5, stock: 10, expected: 20, discrete: true);
      expect(without, 30);
      expect(withExpected, 10);
    });
  });
}
