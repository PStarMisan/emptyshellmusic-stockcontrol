# EmptyShellMusic · StockControl

Умная система складского учёта музыкального магазина **EmptyShellMusic**.
Одна кодовая база Flutter для **Android, Web и Windows**, общая облачная база **Supabase**.
Руководитель в любой момент видит, что есть на складе, кто что получил и что нужно закупить.
Приёмка на Android сразу меняет остаток в Windows и Web (Realtime), без ручной перезагрузки.

**Web-версия:** https://pstarmisan.github.io/emptyshellmusic-stockcontrol/

| | |
|---|---|
| Среда | IntelliJ IDEA + Flutter SDK + Dart |
| Платформы | Android, Web, Windows |
| Backend | Supabase: PostgreSQL, Auth, Storage, Realtime, RLS, RPC |
| CI/CD | GitHub Actions: `flutter analyze`, `flutter test`, `flutter build web`, проверка SQL, деплой на GitHub Pages |

## Возможности

| Роль | Что доступно |
|---|---|
| **Руководитель** (1) | Дашборд: стоимость запасов, позиции, к закупке, нет в наличии, график движения, расход по категориям, последние операции; цены; сотрудники и склады; подтверждение инвентаризаций; все операции |
| **Кладовщик** (3) | Приёмка, выдача, списание, возврат по выдаче, перемещение; сканер штрихкодов; инвентаризация; одобрение и выдача заявок; приёмка поставок. Только свои склады |
| **Снабженец** (1) | Рекомендации по закупкам, заказы поставщикам (черновик → заказано → частично получено → получено / отменено), поставщики, закупочные цены |
| **Сотрудник** (7) | Заявки на материалы, статус заявок, своя история получения, просмотр наличия |

Экраны: дашборд, каталог с поиском и фильтрами, карточка товара, операции кладовщика, сканирование штрихкода, инвентаризация, закупки и рекомендации, заявки, управление пользователями и складами, профиль с переключением темы.

Дизайн: тёмный графит + фиолетовый/индиго (`#7C3AED` / `#6366F1`), светлая и тёмная темы, единая дизайн-система (`lib/core/theme.dart`), нижняя навигация на телефоне и боковое меню на планшете/десктопе/web. Состояния: shimmer-загрузка, пустые списки с музыкальными иллюстрациями, ошибки, нет сети, подтверждение операций. Анимации: переходы, каскадное появление списков, подсветка изменения остатков.

## Скриншоты

Снято с опубликованной Web-версии (вход через Debug-режим под руководителем).

| Каталог с фильтрами | Журнал операций |
|---|---|
| ![Каталог](docs/screenshots/catalog.jpg) | ![Операции](docs/screenshots/operations.jpg) |

| Рекомендации по закупкам | Телефон: нижняя навигация |
|---|---|
| ![Закупки](docs/screenshots/purchases.jpg) | <img src="docs/screenshots/mobile.jpg" width="260" alt="Мобильная версия"> |

## Архитектура

```
Android / Web / Windows
        ↓ единый Flutter-клиент (supabase_flutter, publishable/anon key)
Supabase: Auth + PostgreSQL + Storage + Realtime + RLS + RPC
```

```
lib/
  core/        конфиг, тема (дизайн-система), форматирование, ошибки, AppState, Realtime
  data/        модели и Repository (все складские изменения — только через RPC)
  widgets/     shimmer, пустые состояния, иллюстрации, карточки, журнал движений
  features/    auth, dashboard, catalog, operations, scanner, inventory,
               purchases, requests, history, admin, profile, shell
supabase/
  migrations/  0001 схема · 0002 RLS и триггеры · 0003 RPC-операции · 0004 аналитика, Realtime, Storage
  seed/        01_auth_users.sql (12 аккаунтов) · 02_seed.sql (данные)
  storage/     30+ изображений товаров для бакета product-images
  test/        приёмочные испытания на уровне БД
tools/         генераторы seed.sql и изображений (воспроизводимые)
test/          автотесты Flutter
```

## Схема БД

```mermaid
erDiagram
  profiles ||--o{ warehouse_access : "доступ"
  warehouses ||--o{ warehouse_access : ""
  categories ||--o{ products : ""
  units ||--o{ products : ""
  products ||--|| product_costs : "закупочная цена (защищена)"
  products ||--o{ stock_balances : ""
  warehouses ||--o{ stock_balances : "товар+склад уникально"
  products ||--o{ stock_movements : ""
  warehouses ||--o{ stock_movements : "склад / склад-получатель"
  profiles ||--o{ stock_movements : "автор / получатель"
  stock_movements ||--o{ stock_movements : "возврат → выдача"
  suppliers ||--o{ purchase_orders : ""
  purchase_orders ||--o{ purchase_items : ""
  purchase_items ||--o{ stock_movements : "приёмка"
  profiles ||--o{ requests : "сотрудник"
  requests ||--o{ request_items : ""
  requests ||--o{ stock_movements : "выдача по заявке"
  inventory_sessions ||--o{ inventory_items : ""
  inventory_sessions ||--o{ stock_movements : "корректировки"
  profiles ||--o{ audit_log : ""
```

Ограничения: PK/FK, уникальные артикулы и штрихкоды, уникальная пара товар–склад, `quantity > 0` у движений, `quantity >= 0` у остатков, допустимые статусы (`check`), `numeric` для денег и дробных единиц, индексы по товару, складу, дате и статусу. Обязательная причина списания, привязка возврата к выдаче, получатель выдачи.

## Безопасность и транзакции

- В приложении только **publishable/anon key**; `service_role`, пароль БД и пароли аккаунтов в репозиторий не попадают.
- **RLS** на всех таблицах: кладовщик и сотрудник видят только разрешённые склады (`warehouse_access`); сотрудник — только свои заявки и свою историю.
- **Закупочные цены** — в отдельной таблице `product_costs` (только руководитель и снабженец); кладовщик получает позиции заказа для приёмки через RPC `get_receivable_items` без цен.
- **Роль нельзя сменить** из обычного профиля (триггер `protect_profile`); регистрация всегда даёт роль «Сотрудник».
- Все складские операции — **RPC `SECURITY DEFINER`** в одной транзакции: проверка прав → `SELECT … FOR UPDATE` строк остатков → проверка количества → запись движения. Ошибка откатывает всё.
- **Отрицательные остатки запрещены** (`check` + проверка в RPC). **Проведённые движения нельзя изменить или удалить** (триггер `IMMUTABLE` + нет политик записи).
- **`operation_id`** (UUID, уникальный) + `pg_advisory_xact_lock`: повторный запрос возвращает `duplicate: true` и не создаёт второе движение. При потере сети клиент не показывает ложный успех: экран «Результат неизвестен» и повтор с тем же `operation_id`.
- **Инвентаризация**: версия строки остатка запоминается при пересчёте; если по позиции было движение — требуется пересчёт. Подтверждение создаёт корректировки ровно один раз.
- **Realtime**: подписка на `stock_balances`, `stock_movements`, `requests`, `purchase_orders`, `inventory_*`; после reconnect экраны перечитывают данные.

## Алгоритм рекомендации по закупке

```
Закуп = max(0, средний расход × период + страховой запас − остаток − ожидаемое поступление)
```
Средний расход — выдачи и списания за последние 30 календарных дней / 30 (дни без расхода учитываются, перемещения не считаются расходом). Ожидаемое поступление — неполученное количество в заказах со статусом «заказано» / «частично получено». Штучные товары округляются вверх. Реализовано в SQL (`calc_purchase_qty`, `purchase_recommendations`) и продублировано в Dart (`PurchaseCalc`) с тестами (пример из задания: 84 + 10 − 35 − 20 = **39**).

## Тестовые данные

Seed генерируется скриптом `tools/generate_seed.py` моделированием 60 дней работы магазина, поэтому история согласована: **начальные остатки + движения = текущие остатки** (проверяется функцией `check_stock_consistency()` в конце seed и в CI).

| Данные | Объём |
|---|---|
| Склады | 3 (Центральный, Магазин на Абая, Интернет-склад) |
| Категории | 9 (гитары, клавишные, ударные, звук, наушники/мониторы, аксессуары, DJ, духовые/смычковые, плагины FL Studio) |
| Товары | 107 (артикулы, EAN-13, 6 единиц измерения: шт, компл, пара, уп, м, лиц) |
| Фото товаров | 41 |
| Остатки товар–склад | 180 (14 дефицитных, 23 нулевых) |
| Поставщики | 12 |
| Пользователи | 12 (1 руководитель, 3 кладовщика, 1 снабженец, 7 сотрудников) |
| Движения | 544 за 60 дней (все 6 типов) |
| Заказы поставщикам | 25, 85 позиций, все статусы, ожидаемые поставки |
| Инвентаризации | 6, 72 позиции, излишки и недостачи |
| Заявки | 30, 67 позиций, все статусы |

Товары с высоким (струны, медиаторы, кабели), средним и низким (инструменты) расходом; плагины FL Studio — виртуальные покупки (единица «лицензия»).

## Запуск

### 1. Supabase
1. Создайте проект на [supabase.com](https://supabase.com).
2. **SQL Editor** → выполните по порядку файлы `supabase/migrations/*.sql`.
3. Выполните `supabase/seed/01_auth_users.sql` — создаст 12 тестовых аккаунтов `…@emptyshell.test` и **выведет сгенерированный пароль** (сохраните его; в репозитории пароля нет).
4. Выполните `supabase/seed/02_seed.sql`.
5. **Storage** → бакет `product-images` → создайте папку `products` и загрузите файлы из `supabase/storage/product-images/products/`.
6. **Authentication → URL Configuration**: добавьте адрес Web-версии в Site URL / Redirect URLs.

### 2. Приложение
URL и publishable key проекта указаны в `lib/core/config.dart` (их можно переопределить через `--dart-define`).

```bash
flutter pub get
flutter run -d chrome   --dart-define=DEBUG_PASSWORD=<пароль из шага 1.3>
flutter run -d windows  --dart-define=DEBUG_PASSWORD=<пароль>
flutter run -d <android> --dart-define=DEBUG_PASSWORD=<пароль>
```

В IntelliJ IDEA: *Run → Edit Configurations → Additional run args*: `--dart-define=DEBUG_PASSWORD=...`.

### Debug-режим
Если задан `DEBUG_PASSWORD`, на экране входа появляется панель **«Debug-режим: вход в один клик»** со всеми 12 тестовыми аккаунтами, сгруппированными по ролям. В CI пароль берётся из секрета репозитория `DEBUG_PASSWORD`. Без него приложение работает с обычным входом и регистрацией.

### Тесты
```bash
flutter analyze
flutter test                     # 6 наборов тестов: формула закупки, форматирование, UUID/EAN, ошибки, модели, виджеты
```
SQL-приёмочные испытания (локальный PostgreSQL 16, см. `.github/workflows/ci.yml`):
```bash
psql -f supabase/test/00_supabase_mock.sql && for f in supabase/migrations/*.sql; do psql -f $f; done
psql -f supabase/seed/01_auth_users.sql && psql -f supabase/seed/02_seed.sql
psql -f supabase/test/acceptance.sql     # 30 проверок
bash supabase/test/concurrency.sh        # одновременное списание
```

## Приёмочные испытания

| Сценарий | Как проверено |
|---|---|
| Одновременное списание (10, два запроса по 7) | `concurrency.sh`: один успешен, второй `INSUFFICIENT_STOCK`, остаток 3 |
| Перемещение 20 единиц A → B, откат при ошибке | `acceptance.sql`, п. 3 |
| Повтор `operation_id` | `acceptance.sql`, п. 1: одно движение, `duplicate: true` |
| Закупка учитывает расход, остаток и поставки | `calc_purchase_qty`, `purchase_recommendations`, тесты Dart |
| Инвентаризация подтверждается один раз | `acceptance.sql`, п. 6 |
| Сотрудник не читает цены и чужие заявки через API | `acceptance.sql`, п. 8 (RLS) |
| Потеря сети: нет ложного успеха | экран «Результат неизвестен» + повтор с тем же `operation_id` |
| Синхронизация Android ↔ Web ↔ Windows | Supabase Realtime |
| Фильтры, графики, поиск на всей базе | каталог/журнал/дашборд на seed-данных |

## Git

Разработка по этапам в feature-ветках (`feature/database`, `feature/auth-catalog`, `feature/warehouse-operations`, `feature/purchases-analytics`) с Pull Request в `main`; задачи — в GitHub Issues.

---
Данные вымышленные. Иконки товаров — Material Design Icons (Apache 2.0), шрифт Inter (SIL OFL).
