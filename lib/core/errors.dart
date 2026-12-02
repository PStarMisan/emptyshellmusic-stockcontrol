import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

enum AppErrorKind { network, auth, forbidden, insufficientStock, validation, conflict, notFound, unknown }

/// Ошибка приложения с понятным пользователю сообщением.
class AppError implements Exception {
  final AppErrorKind kind;
  final String message;
  final Object? cause;
  const AppError(this.kind, this.message, [this.cause]);

  bool get isNetwork => kind == AppErrorKind.network;

  /// Ошибки сети: результат операции на сервере неизвестен — нельзя
  /// показывать ни успех, ни отказ; нужно перепроверить тем же operation_id.
  static bool looksLikeNetwork(Object e) {
    final s = e.toString().toLowerCase();
    return e is TimeoutException ||
        s.contains('socketexception') ||
        s.contains('clientexception') ||
        s.contains('failed host lookup') ||
        s.contains('connection refused') ||
        s.contains('connection closed') ||
        s.contains('network is unreachable') ||
        s.contains('xmlhttprequest error') ||
        s.contains('failed to fetch') ||
        s.contains('authretryablefetchexception');
  }

  /// Коды из RPC имеют вид «INSUFFICIENT_STOCK: текст для пользователя».
  static AppError from(Object e) {
    if (e is AppError) return e;
    if (looksLikeNetwork(e)) {
      return AppError(AppErrorKind.network, 'Нет соединения с сервером. Проверьте интернет и повторите.', e);
    }
    if (e is AuthException) {
      final m = e.message.toLowerCase();
      if (m.contains('invalid login')) {
        return AppError(AppErrorKind.auth, 'Неверный email или пароль', e);
      }
      if (m.contains('already registered')) {
        return AppError(AppErrorKind.auth, 'Пользователь с таким email уже зарегистрирован', e);
      }
      if (m.contains('password')) return AppError(AppErrorKind.auth, 'Пароль слишком простой (минимум 6 символов)', e);
      return AppError(AppErrorKind.auth, e.message, e);
    }
    if (e is PostgrestException) return fromMessage(e.message, code: e.code, cause: e);
    if (e is StorageException) return AppError(AppErrorKind.unknown, 'Ошибка хранилища: ${e.message}', e);
    return fromMessage(e.toString(), cause: e);
  }

  static AppError fromMessage(String raw, {String? code, Object? cause}) {
    raw = raw.replaceFirst(RegExp(r'^Exception:\s*'), '');
    final match = RegExp(r'^([A-Z_]+):\s*(.*)$', dotAll: true).firstMatch(raw.trim());
    final tag = match?.group(1);
    final text = match?.group(2) ?? raw;
    final pretty = text.isEmpty ? raw : text[0].toUpperCase() + text.substring(1);
    switch (tag) {
      case 'INSUFFICIENT_STOCK':
        return AppError(AppErrorKind.insufficientStock, pretty, cause);
      case 'FORBIDDEN':
      case 'AUTH_REQUIRED':
        return AppError(AppErrorKind.forbidden, pretty, cause);
      case 'VALIDATION':
        return AppError(AppErrorKind.validation, pretty, cause);
      case 'RECOUNT_REQUIRED':
      case 'ALREADY_ISSUED':
      case 'INVALID_STATUS':
        return AppError(AppErrorKind.conflict, pretty, cause);
      case 'NOT_FOUND':
        return AppError(AppErrorKind.notFound, pretty, cause);
      case 'IMMUTABLE':
        return AppError(AppErrorKind.forbidden, pretty, cause);
    }
    if (code == '42501' || raw.contains('row-level security') || raw.contains('permission denied')) {
      return AppError(AppErrorKind.forbidden, 'Недостаточно прав для этого действия', cause);
    }
    if (code == '23505') return AppError(AppErrorKind.conflict, 'Такая запись уже существует', cause);
    if (code == 'PGRST116') return AppError(AppErrorKind.notFound, 'Запись не найдена', cause);
    return AppError(AppErrorKind.unknown, pretty, cause);
  }

  @override
  String toString() => message;
}
