import 'package:empty_shell_music/core/format.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

String norm(String s) => s.replaceAll(RegExp('[  ]'), ' ');

void main() {
  setUpAll(() => initializeDateFormatting('ru'));

  test('деньги в тенге с разделителями разрядов', () {
    expect(norm(Fmt.money(4850000)), '4 850 000 ₸');
    expect(Fmt.money(null), '—');
  });

  test('компактный формат больших сумм', () {
    expect(Fmt.moneyCompact(4850000), '4,85 млн ₸');
    expect(Fmt.moneyCompact(1200000000), '1,2 млрд ₸');
  });

  test('количество без лишних нулей и с единицей', () {
    expect(Fmt.qty(12.0), '12');
    expect(Fmt.qty(2.5), '2,5');
    expect(Fmt.qtyUnit(3, 'pcs'), '3 шт');
    expect(Fmt.qtyUnit(7.5, 'm'), '7,5 м');
  });

  test('разбор количества с запятой и точкой', () {
    expect(Fmt.parseQty('2,5'), 2.5);
    expect(Fmt.parseQty(' 10 '), 10);
    expect(Fmt.parseQty('abc'), isNull);
  });

  test('штучные и дробные единицы', () {
    expect(Fmt.isDiscrete('pcs'), isTrue);
    expect(Fmt.isDiscrete('lic'), isTrue);
    expect(Fmt.isDiscrete('m'), isFalse);
  });

  test('русские окончания', () {
    expect(Fmt.plural(1, 'позиция', 'позиции', 'позиций'), 'позиция');
    expect(Fmt.plural(3, 'позиция', 'позиции', 'позиций'), 'позиции');
    expect(Fmt.plural(11, 'позиция', 'позиции', 'позиций'), 'позиций');
    expect(Fmt.plural(25, 'позиция', 'позиции', 'позиций'), 'позиций');
  });

  test('относительная дата', () {
    final now = DateTime(2026, 12, 2, 18, 0);
    expect(Fmt.relative(DateTime(2026, 12, 2, 9, 5), now: now), 'сегодня 09:05');
    expect(Fmt.relative(DateTime(2026, 12, 1, 14, 30), now: now), 'вчера 14:30');
    expect(Fmt.relative(DateTime(2026, 11, 20, 8, 0), now: now), '20.11.2026 08:00');
  });

  test('стаж сотрудника', () {
    expect(Fmt.days(1), '1 день');
    expect(Fmt.days(45), '45 дней');
    expect(Fmt.days(400), '1 год 1 мес.');
    expect(Fmt.days(800), '2 года 2 мес.');
    expect(Fmt.days(1830), '5 лет');
  });
}
