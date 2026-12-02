import 'package:intl/intl.dart';

/// Форматирование денег, количеств и дат (русская локаль).
class Fmt {
  Fmt._();

  static final _money = NumberFormat.decimalPattern('ru');
  static final _qty = NumberFormat('#,##0.###', 'ru');

  /// 4850000 → «4 850 000 ₸»
  static String money(num? v) =>
      v == null ? '—' : '${_money.format(v.round()).replaceAll(RegExp('[\u00A0\u202F]'), '\u00A0')}\u00A0₸';

  /// Компактно: 4 850 000 → «4,85 млн ₸»
  static String moneyCompact(num? v) {
    if (v == null) return '—';
    final a = v.abs();
    if (a >= 1e9) return '${_trim((v / 1e9).toStringAsFixed(2))} млрд ₸';
    if (a >= 1e6) return '${_trim((v / 1e6).toStringAsFixed(2))} млн ₸';
    if (a >= 1e4) return '${_trim((v / 1e3).toStringAsFixed(1))} тыс ₸';
    return money(v);
  }

  static String _trim(String s) =>
      (s.contains('.') ? s.replaceFirst(RegExp(r'\.?0+$'), '') : s).replaceAll('.', ',');

  /// Количество без лишних нулей: 12.000 → «12», 2.5 → «2,5»
  static String qty(num? v) => v == null ? '—' : _qty.format(v).replaceAll(RegExp('[\u00A0\u202F]'), ' ');

  static String qtyUnit(num? v, String unit) => '${qty(v)} ${unitName(unit)}';

  static const units = {
    'pcs': 'шт',
    'set': 'компл',
    'pair': 'пара',
    'pack': 'уп',
    'm': 'м',
    'lic': 'лиц',
  };

  static String unitName(String code) => units[code] ?? code;

  /// Штучные единицы — только целые количества
  static bool isDiscrete(String unit) => unit != 'm';

  static String date(DateTime? d) => d == null ? '—' : DateFormat('dd.MM.yyyy', 'ru').format(d.toLocal());
  static String dateTime(DateTime? d) =>
      d == null ? '—' : DateFormat('dd.MM.yyyy HH:mm', 'ru').format(d.toLocal());
  static String time(DateTime? d) => d == null ? '—' : DateFormat('HH:mm', 'ru').format(d.toLocal());
  static String weekday(DateTime d) => DateFormat('E', 'ru').format(d);
  static String dayMonth(DateTime d) => DateFormat('d MMM', 'ru').format(d);

  /// «среда, 2 декабря»
  static String longDate(DateTime d) => DateFormat('EEEE, d MMMM', 'ru').format(d.toLocal());

  /// «сегодня 14:05», «вчера 09:12», «28.11.2026 18:00»
  static String relative(DateTime? d, {DateTime? now}) {
    if (d == null) return '—';
    final local = d.toLocal();
    final n = (now ?? DateTime.now()).toLocal();
    final today = DateTime(n.year, n.month, n.day);
    final day = DateTime(local.year, local.month, local.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'сегодня ${time(local)}';
    if (diff == 1) return 'вчера ${time(local)}';
    return dateTime(local);
  }

  /// Парсинг количества из поля ввода: «2,5» и «2.5»
  static double? parseQty(String s) => double.tryParse(s.trim().replaceAll(' ', '').replaceAll(',', '.'));

  static String plural(int n, String one, String few, String many) {
    final m10 = n % 10, m100 = n % 100;
    if (m10 == 1 && m100 != 11) return one;
    if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return few;
    return many;
  }

  /// Стаж: 45 → «45 дней», 400 → «1 год 1 мес.», 800 → «2 года 2 мес.»
  static String days(int d) {
    if (d < 60) return '$d ${plural(d, 'день', 'дня', 'дней')}';
    final y = d ~/ 365, m = (d % 365) ~/ 30;
    final parts = <String>[
      if (y > 0) '$y ${plural(y, 'год', 'года', 'лет')}',
      if (m > 0) '$m мес.',
    ];
    return parts.join(' ');
  }
}
