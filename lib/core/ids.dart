import 'dart:math';

/// Генерация UUID v4 для operation_id (защита от повторных запросов).
class Ids {
  Ids._();
  static final _rnd = Random.secure();

  static String uuidV4() {
    final b = List<int>.generate(16, (_) => _rnd.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40; // версия 4
    b[8] = (b[8] & 0x3f) | 0x80; // вариант RFC 4122
    String h(int i) => b[i].toRadixString(16).padLeft(2, '0');
    final s = List.generate(16, h).join();
    return '${s.substring(0, 8)}-${s.substring(8, 12)}-${s.substring(12, 16)}-'
        '${s.substring(16, 20)}-${s.substring(20)}';
  }

  static final uuidPattern =
      RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');

  /// Проверка контрольной цифры EAN-13 / EAN-8 (штрихкоды товаров)
  static bool isValidEan(String code) {
    if (!RegExp(r'^\d{8}$|^\d{13}$').hasMatch(code)) return false;
    final digits = code.split('').map(int.parse).toList();
    final check = digits.removeLast();
    var sum = 0;
    for (var i = 0; i < digits.length; i++) {
      final fromRight = digits.length - i;
      sum += digits[i] * (fromRight.isOdd ? 3 : 1);
    }
    return (10 - sum % 10) % 10 == check;
  }
}
