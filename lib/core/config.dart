/// Конфигурация приложения.
///
/// URL и publishable (anon) ключ Supabase — публичные значения: доступ к данным
/// ограничивает RLS. service_role и пароль БД в приложение не попадают никогда.
/// Значения можно переопределить: `--dart-define=SUPABASE_URL=...`.
class AppConfig {
  AppConfig._();

  static const appName = 'EmptyShellMusic';
  static const appSubtitle = 'StockControl';

  static const supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://atsltbdjrvgfsjfuxkim.supabase.co',
  );

  static const supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue:
        'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImF0c2x0YmRqcnZnZnNqZnV4a2ltIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTYyMTk0OTgsImV4cCI6MjExMTc5NTQ5OH0.TeDIaQxF_FKz98B9_S4zgti_V-_7yw5Ns9KOez7dkVE',
  );

  /// Пароль тестовых аккаунтов для Debug-входа. В репозитории не хранится:
  /// передаётся через `--dart-define=DEBUG_PASSWORD=...` (в CI — секрет GitHub).
  static const debugPassword = String.fromEnvironment('DEBUG_PASSWORD');

  /// Debug-режим (быстрый вход под любым тестовым аккаунтом) доступен,
  /// когда задан пароль тестовых аккаунтов.
  static bool get debugLoginEnabled => debugPassword.isNotEmpty;

  static bool get isConfigured =>
      !supabaseUrl.contains('YOUR-PROJECT') && !supabaseAnonKey.contains('YOUR-ANON-KEY');

  static const productImagesBucket = 'product-images';
  static const attachmentsBucket = 'attachments';
  static const avatarsBucket = 'avatars';
}

/// Тестовые аккаунты для Debug-режима (пароль — в DEBUG_PASSWORD).
class DebugAccount {
  final String email;
  final String name;
  final String role;
  final String note;
  const DebugAccount(this.email, this.name, this.role, this.note);
}

const debugAccounts = <DebugAccount>[
  DebugAccount('manager@emptyshell.test', 'Арман Сеитов', 'manager', 'Все склады'),
  DebugAccount('storekeeper1@emptyshell.test', 'Данияр Касымов', 'storekeeper', 'Центральный склад'),
  DebugAccount('storekeeper2@emptyshell.test', 'Мария Ковалёва', 'storekeeper', 'Магазин на Абая'),
  DebugAccount('storekeeper3@emptyshell.test', 'Тимур Ахметов', 'storekeeper', 'Интернет-склад + центральный'),
  DebugAccount('buyer@emptyshell.test', 'Елена Смирнова', 'buyer', 'Закупки, все склады'),
  DebugAccount('employee1@emptyshell.test', 'Алия Жумабекова', 'employee', 'Продавец, магазин'),
  DebugAccount('employee2@emptyshell.test', 'Руслан Ибраев', 'employee', 'Звукорежиссёр'),
  DebugAccount('employee3@emptyshell.test', 'Ольга Ли', 'employee', 'Гитарный мастер'),
  DebugAccount('employee4@emptyshell.test', 'Санжар Тулегенов', 'employee', 'Продавец, магазин'),
  DebugAccount('employee5@emptyshell.test', 'Карина Абдрахманова', 'employee', 'Преподаватель'),
  DebugAccount('employee6@emptyshell.test', 'Ильяс Мамиров', 'employee', 'Техник сцены'),
  DebugAccount('employee7@emptyshell.test', 'Дарья Петренко', 'employee', 'Интернет-магазин'),
];
