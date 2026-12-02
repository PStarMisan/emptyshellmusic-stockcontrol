import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/models.dart';
import '../data/repository.dart';
import 'errors.dart';

enum SessionStatus { loading, signedOut, signedIn, blocked, error }

/// Глобальное состояние: сессия, профиль, справочники, тема, сеть, Realtime.
class AppState extends ChangeNotifier {
  AppState(this.repo, this.prefs) {
    final saved = prefs.getString('theme_mode');
    themeMode = ThemeMode.values.firstWhere((m) => m.name == saved, orElse: () => ThemeMode.dark);
    _authSub = repo.db.auth.onAuthStateChange.listen((e) {
      if (e.event == AuthChangeEvent.signedIn || e.event == AuthChangeEvent.initialSession) {
        if (e.session != null) {
          _loadSession(e.session!.user.id);
        } else {
          _setSignedOut();
        }
      } else if (e.event == AuthChangeEvent.signedOut) {
        _setSignedOut();
      }
    });
    realtime.addListener(_onRealtime);
  }

  /// Руководитель сменил должность или сотрудник — аватарку на другом устройстве: обновляем свой профиль
  void _onRealtime() {
    final e = realtime.value;
    if (e.table != 'profiles' || profile == null) return;
    final id = e.record['id'];
    if (id == null || id == profile!.id) {
      refreshProfile().catchError((Object _) {});
    }
  }

  final Repository repo;
  final SharedPreferences prefs;
  StreamSubscription<AuthState>? _authSub;

  SessionStatus status = SessionStatus.loading;
  String? sessionError;
  Profile? profile;
  List<Warehouse> warehouses = const [];
  List<Category> categories = const [];
  ThemeMode themeMode = ThemeMode.dark;

  /// Склад, выбранный в фильтрах (null — все доступные)
  String? selectedWarehouseId;

  final realtime = RealtimeHub();
  final network = ValueNotifier<bool>(true);

  UserRole get role => profile?.role ?? UserRole.employee;
  bool get isManager => role == UserRole.manager;
  bool get canSeeCosts => role == UserRole.manager || role == UserRole.buyer;
  bool get canOperate => role == UserRole.manager || role == UserRole.storekeeper;
  bool get canEditCatalog => role == UserRole.manager || role == UserRole.buyer;

  /// Склады, к которым у пользователя есть доступ
  List<Warehouse> get myWarehouses {
    if (role == UserRole.manager || role == UserRole.buyer) return warehouses.where((w) => w.isActive).toList();
    final ids = profile?.warehouseIds ?? const [];
    return warehouses.where((w) => ids.contains(w.id) && w.isActive).toList();
  }

  Warehouse? warehouse(String? id) {
    for (final w in warehouses) {
      if (w.id == id) return w;
    }
    return null;
  }

  String warehouseName(String? id) => warehouse(id)?.name ?? '—';

  Category? category(String? id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<void> _loadSession(String userId) async {
    status = SessionStatus.loading;
    notifyListeners();
    try {
      final p = await repo.profile(userId);
      if (p == null || !p.isActive) {
        profile = p;
        status = SessionStatus.blocked;
        notifyListeners();
        return;
      }
      final results = await Future.wait([repo.warehouses(), repo.categories()]);
      profile = p;
      warehouses = results[0] as List<Warehouse>;
      categories = results[1] as List<Category>;
      final mine = myWarehouses;
      selectedWarehouseId = mine.length == 1 ? mine.first.id : null;
      status = SessionStatus.signedIn;
      sessionError = null;
      network.value = true;
      realtime.start(repo.db, onStatus: (ok) => network.value = ok);
    } catch (e) {
      final err = AppError.from(e);
      sessionError = err.message;
      if (err.isNetwork) network.value = false;
      status = SessionStatus.error;
    }
    notifyListeners();
  }

  Future<void> retrySession() async {
    final user = repo.db.auth.currentUser;
    if (user == null) {
      _setSignedOut();
    } else {
      await _loadSession(user.id);
    }
  }

  Future<void> refreshProfile() async {
    final user = repo.db.auth.currentUser;
    if (user == null) return;
    final p = await repo.profile(user.id);
    if (p != null) {
      profile = p;
      notifyListeners();
    }
  }

  Future<void> refreshWarehouses() async {
    warehouses = await repo.warehouses();
    notifyListeners();
  }

  void _setSignedOut() {
    realtime.stop(repo.db);
    profile = null;
    status = SessionStatus.signedOut;
    notifyListeners();
  }

  Future<void> signOut() async {
    try {
      await repo.signOut();
    } finally {
      _setSignedOut();
    }
  }

  void setTheme(ThemeMode mode) {
    themeMode = mode;
    prefs.setString('theme_mode', mode.name);
    notifyListeners();
  }

  void selectWarehouse(String? id) {
    selectedWarehouseId = id;
    notifyListeners();
  }

  /// Отмечает сетевые ошибки для баннера «Нет сети»
  void reportError(Object e) {
    if (e is AppError && e.isNetwork) network.value = false;
  }

  void reportOk() {
    if (!network.value) network.value = true;
  }

  @override
  void dispose() {
    _authSub?.cancel();
    realtime.dispose();
    network.dispose();
    super.dispose();
  }
}

/// Событие Realtime: какая таблица изменилась
class RealtimeEvent {
  final String table;
  final int tick;
  final Map<String, dynamic> record;
  const RealtimeEvent(this.table, this.tick, [this.record = const {}]);
}

/// Подписка на изменения в БД (Supabase Realtime). Экраны слушают нужные
/// таблицы и перезагружают данные. После восстановления соединения
/// рассылается событие '*' — все экраны перечитывают данные.
class RealtimeHub extends ValueNotifier<RealtimeEvent> {
  RealtimeHub() : super(const RealtimeEvent('', 0));

  static const tables = [
    'stock_balances',
    'stock_movements',
    'requests',
    'purchase_orders',
    'inventory_sessions',
    'inventory_items',
    'products',
    'profiles',
  ];

  RealtimeChannel? _channel;
  int _tick = 0;
  bool _wasDisconnected = false;
  final connected = ValueNotifier<bool>(false);

  void start(SupabaseClient db, {void Function(bool ok)? onStatus}) {
    if (_channel != null) return;
    var ch = db.channel('esm-db-changes');
    for (final t in tables) {
      ch = ch.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: t,
        callback: (payload) => emit(t, payload.newRecord),
      );
    }
    _channel = ch.subscribe((status, error) {
      final ok = status == RealtimeSubscribeStatus.subscribed;
      connected.value = ok;
      onStatus?.call(ok);
      if (ok && _wasDisconnected) {
        _wasDisconnected = false;
        emit('*'); // повторная загрузка после reconnect
      }
      if (!ok) _wasDisconnected = true;
    });
  }

  void emit(String table, [Map<String, dynamic> record = const {}]) {
    value = RealtimeEvent(table, ++_tick, record);
  }

  void stop(SupabaseClient db) {
    final ch = _channel;
    _channel = null;
    connected.value = false;
    if (ch != null) db.removeChannel(ch);
  }
}
