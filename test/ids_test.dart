import 'package:empty_shell_music/core/ids.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('operation_id — корректный UUID v4', () {
    for (var i = 0; i < 200; i++) {
      expect(Ids.uuidPattern.hasMatch(Ids.uuidV4()), isTrue);
    }
  });

  test('operation_id уникальны', () {
    final ids = {for (var i = 0; i < 5000; i++) Ids.uuidV4()};
    expect(ids.length, 5000);
  });

  test('проверка контрольной цифры EAN-13', () {
    expect(Ids.isValidEan('4006381333931'), isTrue);
    expect(Ids.isValidEan('4006381333932'), isFalse);
    expect(Ids.isValidEan('2000010000005'), isTrue);
    expect(Ids.isValidEan('123'), isFalse);
  });

  test('проверка EAN-8', () {
    expect(Ids.isValidEan('96385074'), isTrue);
    expect(Ids.isValidEan('96385075'), isFalse);
  });
}
