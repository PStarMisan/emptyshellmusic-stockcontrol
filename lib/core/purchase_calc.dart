import 'dart:math' as math;

/// Рекомендация по закупке (та же формула, что и в SQL-функции calc_purchase_qty).
///
/// Закуп = max(0, средний расход × период + страховой запас − остаток − ожидаемое поступление).
/// Средний дневной расход — выдачи и списания за 30 календарных дней / 30
/// (дни без расхода учитываются; перемещения — не расход).
/// Для штучных товаров результат округляется вверх.
class PurchaseCalc {
  PurchaseCalc._();

  static double averageDaily(double consumedIn30Days, {int days = 30}) =>
      days <= 0 ? 0 : consumedIn30Days / days;

  static double recommend({
    required double avgDaily,
    required int periodDays,
    required double safetyStock,
    required double stock,
    required double expected,
    required bool discrete,
  }) {
    final raw = math.max(0.0, avgDaily * periodDays + safetyStock - stock - expected);
    if (discrete) return (raw - 1e-9).ceilToDouble().clamp(0, double.infinity).toDouble();
    return (raw * 1000).roundToDouble() / 1000;
  }
}
