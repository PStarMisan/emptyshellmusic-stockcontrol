import 'dart:async';

import 'package:empty_shell_music/core/errors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('нехватка остатка из RPC превращается в понятную ошибку', () {
    final e = AppError.fromMessage('INSUFFICIENT_STOCK: недостаточно товара на складе: доступно 3, требуется 7');
    expect(e.kind, AppErrorKind.insufficientStock);
    expect(e.message, 'Недостаточно товара на складе: доступно 3, требуется 7');
  });

  test('коды прав, конфликтов и валидации', () {
    expect(AppError.fromMessage('FORBIDDEN: нет доступа к складу').kind, AppErrorKind.forbidden);
    expect(AppError.fromMessage('ALREADY_ISSUED: заявка RQ-1001 уже выдана').kind, AppErrorKind.conflict);
    expect(AppError.fromMessage('RECOUNT_REQUIRED: пересчитайте').kind, AppErrorKind.conflict);
    expect(AppError.fromMessage('VALIDATION: для списания обязательна причина').kind, AppErrorKind.validation);
    expect(AppError.fromMessage('Exception: NOT_FOUND: товар не найден').kind, AppErrorKind.notFound);
  });

  test('RLS-отказ распознаётся как нехватка прав', () {
    final e = AppError.fromMessage('new row violates row-level security policy', code: '42501');
    expect(e.kind, AppErrorKind.forbidden);
  });

  test('сетевые ошибки распознаются — нельзя показывать ложный успех', () {
    expect(AppError.from(TimeoutException('t')).isNetwork, isTrue);
    expect(AppError.from(Exception('ClientException: Failed to fetch')).isNetwork, isTrue);
    expect(AppError.from(Exception('SocketException: Failed host lookup')).isNetwork, isTrue);
    expect(AppError.from(Exception('VALIDATION: x')).isNetwork, isFalse);
  });
}
