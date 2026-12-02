-- =====================================================================
-- EmptyShellMusic StockControl — 0001: схема данных
-- Таблицы, связи, ограничения, индексы.
-- =====================================================================
create extension if not exists pgcrypto;

-- ---------- Справочники ----------
create table public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  email       text not null,
  full_name   text not null default '',
  role        text not null default 'employee'
              check (role in ('manager','storekeeper','buyer','employee')),
  position    text,
  phone       text,
  avatar_url  text,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

create table public.warehouses (
  id          uuid primary key default gen_random_uuid(),
  code        text not null unique check (code ~ '^[A-Z0-9-]{2,12}$'),
  name        text not null,
  address     text,
  description text,
  is_active   boolean not null default true,
  created_at  timestamptz not null default now()
);

create table public.warehouse_access (
  user_id      uuid not null references public.profiles(id) on delete cascade,
  warehouse_id uuid not null references public.warehouses(id) on delete cascade,
  granted_at   timestamptz not null default now(),
  primary key (user_id, warehouse_id)
);

create table public.categories (
  id         uuid primary key default gen_random_uuid(),
  name       text not null unique,
  icon       text not null default 'music_note',
  color      text not null default '#7C3AED',
  sort_order int  not null default 0
);

create table public.units (
  code        text primary key,
  name        text not null,
  is_discrete boolean not null default true   -- штучные → округление вверх, только целые
);

create table public.products (
  id            uuid primary key default gen_random_uuid(),
  sku           text not null unique check (length(sku) between 3 and 32),
  barcode       text not null unique check (barcode ~ '^[0-9]{8,14}$'),
  name          text not null,
  brand         text,
  description   text,
  category_id   uuid not null references public.categories(id),
  unit          text not null references public.units(code),
  sale_price    numeric(14,2) not null default 0 check (sale_price >= 0),
  min_stock     numeric(14,3) not null default 0 check (min_stock >= 0),
  safety_stock  numeric(14,3) not null default 0 check (safety_stock >= 0),
  consumption   text not null default 'medium' check (consumption in ('high','medium','low')),
  is_digital    boolean not null default false,  -- виртуальные товары (плагины)
  image_path    text,
  is_active     boolean not null default true,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now()
);
create index products_category_idx on public.products(category_id);
create index products_name_idx on public.products using btree (lower(name));

-- Закупочные цены — отдельная защищённая таблица (RLS не скрывает столбцы!)
create table public.product_costs (
  product_id     uuid primary key references public.products(id) on delete cascade,
  purchase_price numeric(14,2) not null check (purchase_price >= 0),
  currency       text not null default 'KZT',
  updated_at     timestamptz not null default now(),
  updated_by     uuid references public.profiles(id)
);

-- ---------- Остатки ----------
create table public.stock_balances (
  id            uuid primary key default gen_random_uuid(),
  product_id    uuid not null references public.products(id),
  warehouse_id  uuid not null references public.warehouses(id),
  quantity      numeric(14,3) not null default 0 check (quantity >= 0),   -- отрицательные остатки запрещены
  min_quantity  numeric(14,3) not null default 0 check (min_quantity >= 0),
  location      text,
  version       bigint not null default 0,      -- оптимистическая блокировка для инвентаризации
  updated_at    timestamptz not null default now(),
  unique (product_id, warehouse_id)
);
create index stock_balances_wh_idx on public.stock_balances(warehouse_id);

-- ---------- Поставщики и закупки ----------
create table public.suppliers (
  id             uuid primary key default gen_random_uuid(),
  name           text not null unique,
  contact_person text,
  phone          text,
  email          text,
  address        text,
  bin            text,
  lead_time_days int not null default 7 check (lead_time_days between 0 and 180),
  rating         numeric(2,1) check (rating between 0 and 5),
  notes          text,
  is_active      boolean not null default true,
  created_at     timestamptz not null default now()
);

create table public.purchase_orders (
  id            uuid primary key default gen_random_uuid(),
  number        text not null unique,
  supplier_id   uuid not null references public.suppliers(id),
  warehouse_id  uuid not null references public.warehouses(id),
  status        text not null default 'draft'
                check (status in ('draft','ordered','partial','received','cancelled')),
  expected_date date,
  comment       text,
  created_by    uuid references public.profiles(id),
  created_at    timestamptz not null default now(),
  ordered_at    timestamptz,
  closed_at     timestamptz
);
create index purchase_orders_status_idx on public.purchase_orders(status);
create index purchase_orders_supplier_idx on public.purchase_orders(supplier_id);

create table public.purchase_items (
  id                uuid primary key default gen_random_uuid(),
  order_id          uuid not null references public.purchase_orders(id) on delete cascade,
  product_id        uuid not null references public.products(id),
  quantity          numeric(14,3) not null check (quantity > 0),
  price             numeric(14,2) not null check (price >= 0),
  received_quantity numeric(14,3) not null default 0 check (received_quantity >= 0),
  check (received_quantity <= quantity),
  unique (order_id, product_id)
);
create index purchase_items_product_idx on public.purchase_items(product_id);

-- ---------- Заявки сотрудников ----------
create table public.requests (
  id            uuid primary key default gen_random_uuid(),
  number        text not null unique,
  employee_id   uuid not null references public.profiles(id),
  warehouse_id  uuid not null references public.warehouses(id),
  status        text not null default 'new' check (status in ('new','approved','rejected','issued')),
  comment       text,
  reject_reason text,
  decided_by    uuid references public.profiles(id),
  decided_at    timestamptz,
  issued_by     uuid references public.profiles(id),
  issued_at     timestamptz,
  created_at    timestamptz not null default now(),
  check (status <> 'rejected' or reject_reason is not null)
);
create index requests_employee_idx on public.requests(employee_id);
create index requests_status_idx on public.requests(status);

create table public.request_items (
  id          uuid primary key default gen_random_uuid(),
  request_id  uuid not null references public.requests(id) on delete cascade,
  product_id  uuid not null references public.products(id),
  quantity    numeric(14,3) not null check (quantity > 0),
  unique (request_id, product_id)
);

-- ---------- Инвентаризация ----------
create table public.inventory_sessions (
  id            uuid primary key default gen_random_uuid(),
  number        text not null unique,
  warehouse_id  uuid not null references public.warehouses(id),
  status        text not null default 'draft' check (status in ('draft','submitted','confirmed','cancelled')),
  comment       text,
  created_by    uuid references public.profiles(id),
  created_at    timestamptz not null default now(),
  submitted_at  timestamptz,
  confirmed_by  uuid references public.profiles(id),
  confirmed_at  timestamptz
);

create table public.inventory_items (
  id              uuid primary key default gen_random_uuid(),
  session_id      uuid not null references public.inventory_sessions(id) on delete cascade,
  product_id      uuid not null references public.products(id),
  expected_qty    numeric(14,3) not null check (expected_qty >= 0),
  actual_qty      numeric(14,3) check (actual_qty >= 0),
  balance_version bigint not null default 0,
  counted_by      uuid references public.profiles(id),
  counted_at      timestamptz,
  difference      numeric(14,3) generated always as (coalesce(actual_qty, expected_qty) - expected_qty) stored,
  unique (session_id, product_id)
);

-- ---------- Движения ----------
create table public.stock_movements (
  id                  bigint generated always as identity primary key,
  operation_id        uuid not null unique,      -- защита от повторных запросов
  type                text not null check (type in ('receipt','issue','writeoff','return','transfer','adjustment')),
  product_id          uuid not null references public.products(id),
  warehouse_id        uuid not null references public.warehouses(id),   -- склад операции / склад-источник
  to_warehouse_id     uuid references public.warehouses(id),            -- склад-получатель (перемещение)
  quantity            numeric(14,3) not null check (quantity > 0),      -- положительное количество
  direction           smallint not null default 1 check (direction in (-1, 1)), -- знак корректировки
  balance_after       numeric(14,3),
  recipient_id        uuid references public.profiles(id),
  recipient_name      text,
  reason              text,
  return_of           bigint references public.stock_movements(id),
  request_id          uuid references public.requests(id),
  purchase_item_id    uuid references public.purchase_items(id),
  inventory_session_id uuid references public.inventory_sessions(id),
  attachment_path     text,
  comment             text,
  created_by          uuid references public.profiles(id),
  created_at          timestamptz not null default now(),
  check (type <> 'transfer' or (to_warehouse_id is not null and to_warehouse_id <> warehouse_id)),
  check (type = 'transfer' or to_warehouse_id is null),
  check (type <> 'writeoff' or coalesce(length(trim(reason)), 0) > 0),
  check (type <> 'return' or return_of is not null),
  check (type <> 'issue' or recipient_id is not null or coalesce(length(trim(recipient_name)),0) > 0),
  check (type = 'adjustment' or direction = 1)
);
create index stock_movements_product_idx on public.stock_movements(product_id);
create index stock_movements_wh_idx on public.stock_movements(warehouse_id);
create index stock_movements_to_wh_idx on public.stock_movements(to_warehouse_id);
create index stock_movements_created_idx on public.stock_movements(created_at desc);
create index stock_movements_type_idx on public.stock_movements(type);
create index stock_movements_recipient_idx on public.stock_movements(recipient_id);

-- ---------- Журнал ----------
create table public.audit_log (
  id         bigint generated always as identity primary key,
  actor_id   uuid,
  action     text not null,
  entity     text not null,
  entity_id  text,
  details    jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
create index audit_log_created_idx on public.audit_log(created_at desc);

-- Номера документов
create sequence public.po_number_seq start 1001;
create sequence public.request_number_seq start 1001;
create sequence public.inventory_number_seq start 101;
