-- =====================================================================
-- 0003: атомарные складские операции (RPC)
-- Каждая функция: проверяет права → блокирует строки остатков (FOR UPDATE)
-- → проверяет количество → пишет движение. Всё в одной транзакции:
-- при любой ошибке изменения откатываются целиком.
-- Повторный запрос с тем же operation_id не создаёт второе движение.
-- =====================================================================

-- ---------- Внутренние помощники (не доступны клиентам) ----------
create or replace function public._require_role(variadic roles text[]) returns text
language plpgsql stable security definer set search_path = public as $$
declare v_role text := public.app_role();
begin
  if auth.uid() is null or v_role is null then
    raise exception 'AUTH_REQUIRED: требуется вход в систему' using errcode = '42501';
  end if;
  if not (v_role = any(roles)) then
    raise exception 'FORBIDDEN: недостаточно прав для операции' using errcode = '42501';
  end if;
  return v_role;
end $$;

create or replace function public._require_wh(p_warehouse uuid) returns void
language plpgsql stable security definer set search_path = public as $$
begin
  if p_warehouse is null or not exists (select 1 from public.warehouses where id = p_warehouse and is_active) then
    raise exception 'NOT_FOUND: склад не найден' using errcode = 'P0002';
  end if;
  if not public.has_warehouse_access(p_warehouse) then
    raise exception 'FORBIDDEN: нет доступа к складу' using errcode = '42501';
  end if;
end $$;

-- Проверка количества: > 0, для штучных единиц — только целые
create or replace function public._check_qty(p_product uuid, p_qty numeric) returns void
language plpgsql stable security definer set search_path = public as $$
declare v_discrete boolean;
begin
  select u.is_discrete into v_discrete
    from public.products p join public.units u on u.code = p.unit
   where p.id = p_product and p.is_active;
  if not found then raise exception 'NOT_FOUND: товар не найден' using errcode = 'P0002'; end if;
  if p_qty is null or p_qty <= 0 then
    raise exception 'VALIDATION: количество должно быть больше нуля' using errcode = '22023';
  end if;
  if v_discrete and p_qty <> trunc(p_qty) then
    raise exception 'VALIDATION: для штучного товара количество должно быть целым' using errcode = '22023';
  end if;
end $$;

-- Блокирует строку остатка (создаёт при отсутствии) и возвращает количество
create or replace function public._lock_balance(p_product uuid, p_warehouse uuid) returns numeric
language plpgsql security definer set search_path = public as $$
declare v_qty numeric;
begin
  insert into public.stock_balances(product_id, warehouse_id, quantity, min_quantity)
  select p_product, p_warehouse, 0, p.min_stock from public.products p where p.id = p_product
  on conflict (product_id, warehouse_id) do nothing;
  select quantity into v_qty from public.stock_balances
   where product_id = p_product and warehouse_id = p_warehouse for update;
  return v_qty;
end $$;

-- Изменяет остаток на delta; отрицательный результат запрещён
create or replace function public._apply_delta(p_product uuid, p_warehouse uuid, p_delta numeric) returns numeric
language plpgsql security definer set search_path = public as $$
declare v_qty numeric; v_new numeric;
begin
  v_qty := public._lock_balance(p_product, p_warehouse);
  v_new := v_qty + p_delta;
  if v_new < 0 then
    raise exception 'INSUFFICIENT_STOCK: недостаточно товара на складе: доступно %, требуется %',
      trim_scale(v_qty), trim_scale(-p_delta) using errcode = 'P0001';
  end if;
  update public.stock_balances
     set quantity = v_new, version = version + 1, updated_at = now()
   where product_id = p_product and warehouse_id = p_warehouse;
  return v_new;
end $$;

create or replace function public._derived_op(p_op uuid, p_salt text) returns uuid
language sql immutable as $$ select md5(p_op::text || ':' || p_salt)::uuid $$;

create or replace function public._existing_op(p_op uuid) returns jsonb
language sql stable security definer set search_path = public as $$
  select jsonb_build_object('movement_id', m.id, 'duplicate', true, 'balance_after', m.balance_after, 'type', m.type)
    from public.stock_movements m where m.operation_id = p_op
$$;

-- ---------- Универсальная складская операция ----------
-- Типы: receipt (приёмка), issue (выдача), writeoff (списание),
--       return (возврат по выдаче), transfer (перемещение).
-- Корректировки создаются только подтверждением инвентаризации.
create or replace function public.stock_operation(
  p_operation_id   uuid,
  p_type           text,
  p_product_id     uuid,
  p_warehouse_id   uuid,
  p_quantity       numeric,
  p_to_warehouse_id uuid default null,
  p_recipient_id   uuid default null,
  p_recipient_name text default null,
  p_reason         text default null,
  p_return_of      bigint default null,
  p_attachment_path text default null,
  p_comment        text default null
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_existing jsonb;
  v_balance numeric;
  v_issue record;
  v_returned numeric;
  v_id bigint;
begin
  if p_operation_id is null then
    raise exception 'VALIDATION: не передан operation_id' using errcode = '22023';
  end if;
  -- Идемпотентность: параллельные запросы с одним operation_id выполняются по очереди
  perform pg_advisory_xact_lock(hashtextextended(p_operation_id::text, 0));
  v_existing := public._existing_op(p_operation_id);
  if v_existing is not null then return v_existing; end if;

  perform public._require_role('storekeeper', 'manager');
  if p_type not in ('receipt','issue','writeoff','return','transfer') then
    raise exception 'VALIDATION: недопустимый тип операции %', p_type using errcode = '22023';
  end if;
  perform public._require_wh(p_warehouse_id);
  perform public._check_qty(p_product_id, p_quantity);

  if p_type = 'receipt' then
    v_balance := public._apply_delta(p_product_id, p_warehouse_id, p_quantity);

  elsif p_type = 'issue' then
    if p_recipient_id is null and coalesce(trim(p_recipient_name), '') = '' then
      raise exception 'VALIDATION: укажите получателя' using errcode = '22023';
    end if;
    v_balance := public._apply_delta(p_product_id, p_warehouse_id, -p_quantity);

  elsif p_type = 'writeoff' then
    if coalesce(trim(p_reason), '') = '' then
      raise exception 'VALIDATION: для списания обязательна причина' using errcode = '22023';
    end if;
    v_balance := public._apply_delta(p_product_id, p_warehouse_id, -p_quantity);

  elsif p_type = 'return' then
    select * into v_issue from public.stock_movements where id = p_return_of for update;
    if not found or v_issue.type <> 'issue' or v_issue.product_id <> p_product_id then
      raise exception 'VALIDATION: возврат должен ссылаться на выдачу этого товара' using errcode = '22023';
    end if;
    select coalesce(sum(quantity), 0) into v_returned
      from public.stock_movements where type = 'return' and return_of = p_return_of;
    if v_returned + p_quantity > v_issue.quantity then
      raise exception 'VALIDATION: нельзя вернуть больше выданного (выдано %, уже возвращено %)',
        trim_scale(v_issue.quantity), trim_scale(v_returned) using errcode = '22023';
    end if;
    p_recipient_id := coalesce(p_recipient_id, v_issue.recipient_id);
    p_recipient_name := coalesce(p_recipient_name, v_issue.recipient_name);
    v_balance := public._apply_delta(p_product_id, p_warehouse_id, p_quantity);

  elsif p_type = 'transfer' then
    if p_to_warehouse_id is null or p_to_warehouse_id = p_warehouse_id then
      raise exception 'VALIDATION: выберите другой склад-получатель' using errcode = '22023';
    end if;
    perform public._require_wh(p_to_warehouse_id);
    -- Блокируем обе строки в фиксированном порядке — без взаимоблокировок
    if p_warehouse_id::text < p_to_warehouse_id::text then
      perform public._lock_balance(p_product_id, p_warehouse_id);
      perform public._lock_balance(p_product_id, p_to_warehouse_id);
    else
      perform public._lock_balance(p_product_id, p_to_warehouse_id);
      perform public._lock_balance(p_product_id, p_warehouse_id);
    end if;
    v_balance := public._apply_delta(p_product_id, p_warehouse_id, -p_quantity);
    perform public._apply_delta(p_product_id, p_to_warehouse_id, p_quantity);
  end if;

  insert into public.stock_movements(operation_id, type, product_id, warehouse_id, to_warehouse_id,
      quantity, balance_after, recipient_id, recipient_name, reason, return_of,
      attachment_path, comment, created_by)
  values (p_operation_id, p_type, p_product_id, p_warehouse_id,
      case when p_type = 'transfer' then p_to_warehouse_id end,
      p_quantity, v_balance, p_recipient_id, nullif(trim(p_recipient_name), ''), nullif(trim(p_reason), ''),
      case when p_type = 'return' then p_return_of end,
      p_attachment_path, nullif(trim(p_comment), ''), auth.uid())
  returning id into v_id;

  return jsonb_build_object('movement_id', v_id, 'duplicate', false, 'balance_after', v_balance, 'type', p_type);
end $$;

-- Настройки остатка: минимум и место хранения (количество так менять нельзя)
create or replace function public.set_balance_settings(p_product_id uuid, p_warehouse_id uuid,
  p_min_quantity numeric, p_location text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform public._require_role('manager', 'storekeeper');
  perform public._require_wh(p_warehouse_id);
  if p_min_quantity < 0 then raise exception 'VALIDATION: минимум не может быть отрицательным'; end if;
  perform public._lock_balance(p_product_id, p_warehouse_id);
  update public.stock_balances set min_quantity = p_min_quantity, location = nullif(trim(p_location), ''),
         updated_at = now()
   where product_id = p_product_id and warehouse_id = p_warehouse_id;
  perform public.write_audit('balance_settings', 'stock_balances', p_product_id::text,
    jsonb_build_object('warehouse_id', p_warehouse_id, 'min', p_min_quantity, 'location', p_location));
end $$;

-- ---------- Закупки ----------
create or replace function public.create_purchase_order(p_supplier_id uuid, p_warehouse_id uuid,
  p_expected_date date, p_items jsonb, p_comment text default null, p_submit boolean default false)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_item jsonb; v_cnt int := 0;
begin
  perform public._require_role('buyer', 'manager');
  perform public._require_wh(p_warehouse_id);
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'VALIDATION: добавьте хотя бы одну позицию' using errcode = '22023';
  end if;
  insert into public.purchase_orders(number, supplier_id, warehouse_id, status, expected_date, comment, created_by, ordered_at)
  values ('PO-' || nextval('public.po_number_seq'), p_supplier_id, p_warehouse_id,
          case when p_submit then 'ordered' else 'draft' end, p_expected_date, p_comment, auth.uid(),
          case when p_submit then now() end)
  returning id into v_id;
  for v_item in select * from jsonb_array_elements(p_items) loop
    perform public._check_qty((v_item->>'product_id')::uuid, (v_item->>'quantity')::numeric);
    if coalesce((v_item->>'price')::numeric, -1) < 0 then
      raise exception 'VALIDATION: цена не может быть отрицательной' using errcode = '22023';
    end if;
    insert into public.purchase_items(order_id, product_id, quantity, price)
    values (v_id, (v_item->>'product_id')::uuid, (v_item->>'quantity')::numeric, (v_item->>'price')::numeric);
    v_cnt := v_cnt + 1;
  end loop;
  perform public.write_audit('create', 'purchase_orders', v_id::text, jsonb_build_object('items', v_cnt));
  return v_id;
end $$;

create or replace function public.set_purchase_order_status(p_order_id uuid, p_status text)
returns void language plpgsql security definer set search_path = public as $$
declare v_old text;
begin
  perform public._require_role('buyer', 'manager');
  select status into v_old from public.purchase_orders where id = p_order_id for update;
  if not found then raise exception 'NOT_FOUND: заказ не найден' using errcode = 'P0002'; end if;
  if not ((v_old = 'draft' and p_status in ('ordered','cancelled'))
       or (v_old in ('ordered','partial') and p_status = 'cancelled')) then
    raise exception 'INVALID_STATUS: переход % → % недопустим', v_old, p_status using errcode = 'P0001';
  end if;
  update public.purchase_orders
     set status = p_status,
         ordered_at = case when p_status = 'ordered' then now() else ordered_at end,
         closed_at = case when p_status = 'cancelled' then now() else closed_at end
   where id = p_order_id;
  perform public.write_audit('status', 'purchase_orders', p_order_id::text,
    jsonb_build_object('from', v_old, 'to', p_status));
end $$;

-- Позиции для приёмки без закупочных цен (для кладовщика)
create or replace function public.get_receivable_items(p_order_id uuid)
returns table(item_id uuid, product_id uuid, sku text, name text, unit text,
              quantity numeric, received_quantity numeric)
language plpgsql stable security definer set search_path = public as $$
declare v_wh uuid;
begin
  perform public._require_role('storekeeper', 'manager', 'buyer');
  select warehouse_id into v_wh from public.purchase_orders where id = p_order_id;
  perform public._require_wh(v_wh);
  return query
    select pi.id, p.id, p.sku, p.name, p.unit, pi.quantity, pi.received_quantity
      from public.purchase_items pi join public.products p on p.id = pi.product_id
     where pi.order_id = p_order_id order by p.name;
end $$;

-- Приёмка по заказу: обновляет остатки, полученное количество и статус
create or replace function public.receive_purchase(p_operation_id uuid, p_order_id uuid, p_items jsonb,
  p_attachment_path text default null, p_comment text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_order record; v_item jsonb; v_pi record; v_qty numeric; v_balance numeric;
  v_open int; v_cnt int := 0; v_first boolean := true;
begin
  perform pg_advisory_xact_lock(hashtextextended(p_operation_id::text, 0));
  if exists (select 1 from public.stock_movements where operation_id = p_operation_id) then
    return jsonb_build_object('duplicate', true, 'order_id', p_order_id);
  end if;
  perform public._require_role('storekeeper', 'manager');
  select * into v_order from public.purchase_orders where id = p_order_id for update;
  if not found then raise exception 'NOT_FOUND: заказ не найден' using errcode = 'P0002'; end if;
  perform public._require_wh(v_order.warehouse_id);
  if v_order.status not in ('ordered','partial') then
    raise exception 'INVALID_STATUS: принять можно только заказанный товар (статус: %)', v_order.status;
  end if;
  for v_item in select * from jsonb_array_elements(p_items) loop
    v_qty := (v_item->>'quantity')::numeric;
    continue when coalesce(v_qty, 0) = 0;
    select * into v_pi from public.purchase_items
     where id = (v_item->>'item_id')::uuid and order_id = p_order_id for update;
    if not found then raise exception 'NOT_FOUND: позиция заказа не найдена' using errcode = 'P0002'; end if;
    perform public._check_qty(v_pi.product_id, v_qty);
    if v_pi.received_quantity + v_qty > v_pi.quantity then
      raise exception 'VALIDATION: нельзя принять больше заказанного (осталось %)',
        trim_scale(v_pi.quantity - v_pi.received_quantity) using errcode = '22023';
    end if;
    v_balance := public._apply_delta(v_pi.product_id, v_order.warehouse_id, v_qty);
    update public.purchase_items set received_quantity = received_quantity + v_qty where id = v_pi.id;
    insert into public.product_costs(product_id, purchase_price, updated_by)
    values (v_pi.product_id, v_pi.price, auth.uid())
    on conflict (product_id) do update set purchase_price = excluded.purchase_price, updated_at = now(), updated_by = excluded.updated_by;
    insert into public.stock_movements(operation_id, type, product_id, warehouse_id, quantity, balance_after,
        purchase_item_id, attachment_path, comment, created_by, reason)
    values (case when v_first then p_operation_id else public._derived_op(p_operation_id, v_pi.id::text) end,
        'receipt', v_pi.product_id, v_order.warehouse_id, v_qty, v_balance, v_pi.id, p_attachment_path,
        coalesce(nullif(trim(p_comment), ''), 'Приёмка по заказу ' || v_order.number), auth.uid(), v_order.number);
    v_first := false; v_cnt := v_cnt + 1;
  end loop;
  if v_cnt = 0 then raise exception 'VALIDATION: укажите количество хотя бы по одной позиции' using errcode = '22023'; end if;
  select count(*) into v_open from public.purchase_items where order_id = p_order_id and received_quantity < quantity;
  update public.purchase_orders
     set status = case when v_open = 0 then 'received' else 'partial' end,
         closed_at = case when v_open = 0 then now() else null end
   where id = p_order_id;
  return jsonb_build_object('duplicate', false, 'order_id', p_order_id, 'lines', v_cnt,
    'status', case when v_open = 0 then 'received' else 'partial' end);
end $$;

-- ---------- Заявки сотрудников ----------
create or replace function public.create_request(p_warehouse_id uuid, p_items jsonb, p_comment text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_item jsonb;
begin
  perform public._require_role('employee', 'storekeeper', 'buyer', 'manager');
  perform public._require_wh(p_warehouse_id);
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'VALIDATION: добавьте хотя бы один товар' using errcode = '22023';
  end if;
  insert into public.requests(number, employee_id, warehouse_id, comment)
  values ('RQ-' || nextval('public.request_number_seq'), auth.uid(), p_warehouse_id, nullif(trim(p_comment), ''))
  returning id into v_id;
  for v_item in select * from jsonb_array_elements(p_items) loop
    perform public._check_qty((v_item->>'product_id')::uuid, (v_item->>'quantity')::numeric);
    insert into public.request_items(request_id, product_id, quantity)
    values (v_id, (v_item->>'product_id')::uuid, (v_item->>'quantity')::numeric);
  end loop;
  return v_id;
end $$;

-- Одобрение не списывает товар — списание только при выдаче
create or replace function public.decide_request(p_request_id uuid, p_approve boolean, p_reason text default null)
returns void language plpgsql security definer set search_path = public as $$
declare v_req record;
begin
  perform public._require_role('manager', 'storekeeper');
  select * into v_req from public.requests where id = p_request_id for update;
  if not found then raise exception 'NOT_FOUND: заявка не найдена' using errcode = 'P0002'; end if;
  perform public._require_wh(v_req.warehouse_id);
  if v_req.status <> 'new' then
    raise exception 'INVALID_STATUS: заявка уже рассмотрена (статус: %)', v_req.status;
  end if;
  if not p_approve and coalesce(trim(p_reason), '') = '' then
    raise exception 'VALIDATION: укажите причину отклонения' using errcode = '22023';
  end if;
  update public.requests
     set status = case when p_approve then 'approved' else 'rejected' end,
         reject_reason = case when p_approve then null else trim(p_reason) end,
         decided_by = auth.uid(), decided_at = now()
   where id = p_request_id;
end $$;

-- Выдача по заявке: повторная выдача запрещена
create or replace function public.issue_request(p_operation_id uuid, p_request_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_req record; v_it record; v_balance numeric; v_first boolean := true; v_emp text;
begin
  perform pg_advisory_xact_lock(hashtextextended(p_operation_id::text, 0));
  if exists (select 1 from public.stock_movements where operation_id = p_operation_id) then
    return jsonb_build_object('duplicate', true, 'request_id', p_request_id);
  end if;
  perform public._require_role('storekeeper', 'manager');
  select * into v_req from public.requests where id = p_request_id for update;
  if not found then raise exception 'NOT_FOUND: заявка не найдена' using errcode = 'P0002'; end if;
  perform public._require_wh(v_req.warehouse_id);
  if v_req.status = 'issued' then
    raise exception 'ALREADY_ISSUED: заявка % уже выдана', v_req.number using errcode = 'P0001';
  end if;
  if v_req.status <> 'approved' then
    raise exception 'INVALID_STATUS: выдать можно только одобренную заявку (статус: %)', v_req.status;
  end if;
  select full_name into v_emp from public.profiles where id = v_req.employee_id;
  for v_it in select * from public.request_items where request_id = p_request_id order by product_id loop
    v_balance := public._apply_delta(v_it.product_id, v_req.warehouse_id, -v_it.quantity);
    insert into public.stock_movements(operation_id, type, product_id, warehouse_id, quantity, balance_after,
        recipient_id, recipient_name, request_id, comment, created_by)
    values (case when v_first then p_operation_id else public._derived_op(p_operation_id, v_it.id::text) end,
        'issue', v_it.product_id, v_req.warehouse_id, v_it.quantity, v_balance,
        v_req.employee_id, v_emp, p_request_id, 'Выдача по заявке ' || v_req.number, auth.uid());
    v_first := false;
  end loop;
  update public.requests set status = 'issued', issued_by = auth.uid(), issued_at = now() where id = p_request_id;
  return jsonb_build_object('duplicate', false, 'request_id', p_request_id);
end $$;

-- ---------- Инвентаризация ----------
-- Стратегия: проверка версии остатков. В сессии запоминается version строки
-- stock_balances; если до подтверждения по позиции прошло движение,
-- подтверждение отклоняется и требуется пересчёт этой позиции.
create or replace function public.create_inventory_session(p_warehouse_id uuid,
  p_product_ids uuid[] default null, p_comment text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_cnt int;
begin
  perform public._require_role('storekeeper', 'manager');
  perform public._require_wh(p_warehouse_id);
  insert into public.inventory_sessions(number, warehouse_id, comment, created_by)
  values ('INV-' || nextval('public.inventory_number_seq'), p_warehouse_id, nullif(trim(p_comment), ''), auth.uid())
  returning id into v_id;
  insert into public.inventory_items(session_id, product_id, expected_qty, balance_version)
  select v_id, b.product_id, b.quantity, b.version
    from public.stock_balances b
   where b.warehouse_id = p_warehouse_id
     and (p_product_ids is null or b.product_id = any(p_product_ids));
  get diagnostics v_cnt = row_count;
  if v_cnt = 0 then raise exception 'VALIDATION: на складе нет позиций для пересчёта' using errcode = '22023'; end if;
  return v_id;
end $$;

create or replace function public.save_inventory_count(p_item_id uuid, p_actual numeric)
returns void language plpgsql security definer set search_path = public as $$
declare v_it record; v_s record;
begin
  perform public._require_role('storekeeper', 'manager');
  select * into v_it from public.inventory_items where id = p_item_id for update;
  if not found then raise exception 'NOT_FOUND: позиция не найдена' using errcode = 'P0002'; end if;
  select * into v_s from public.inventory_sessions where id = v_it.session_id;
  perform public._require_wh(v_s.warehouse_id);
  if v_s.status <> 'draft' then raise exception 'INVALID_STATUS: сессия уже отправлена'; end if;
  if p_actual is null or p_actual < 0 then raise exception 'VALIDATION: факт не может быть отрицательным' using errcode = '22023'; end if;
  if p_actual > 0 then perform public._check_qty(v_it.product_id, p_actual); end if;
  update public.inventory_items set actual_qty = p_actual, counted_by = auth.uid(), counted_at = now() where id = p_item_id;
end $$;

-- Пересчёт позиции: обновляет учётное количество и версию
create or replace function public.refresh_inventory_item(p_item_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_it record; v_s record;
begin
  perform public._require_role('storekeeper', 'manager');
  select * into v_it from public.inventory_items where id = p_item_id for update;
  select * into v_s from public.inventory_sessions where id = v_it.session_id;
  perform public._require_wh(v_s.warehouse_id);
  if v_s.status not in ('draft','submitted') then raise exception 'INVALID_STATUS: сессия закрыта'; end if;
  update public.inventory_items i
     set expected_qty = b.quantity, balance_version = b.version, actual_qty = null, counted_at = null
    from public.stock_balances b
   where i.id = p_item_id and b.product_id = i.product_id and b.warehouse_id = v_s.warehouse_id;
  if v_s.status = 'submitted' then
    update public.inventory_sessions set status = 'draft', submitted_at = null where id = v_s.id;
  end if;
end $$;

create or replace function public._stale_inventory_items(p_session_id uuid) returns text
language sql stable security definer set search_path = public as $$
  select string_agg(p.name, ', ' order by p.name)
    from public.inventory_items i
    join public.inventory_sessions s on s.id = i.session_id
    join public.stock_balances b on b.product_id = i.product_id and b.warehouse_id = s.warehouse_id
    join public.products p on p.id = i.product_id
   where i.session_id = p_session_id and b.version <> i.balance_version
$$;

create or replace function public.submit_inventory(p_session_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_s record; v_stale text;
begin
  perform public._require_role('storekeeper', 'manager');
  select * into v_s from public.inventory_sessions where id = p_session_id for update;
  if not found then raise exception 'NOT_FOUND: сессия не найдена' using errcode = 'P0002'; end if;
  perform public._require_wh(v_s.warehouse_id);
  if v_s.status <> 'draft' then raise exception 'INVALID_STATUS: сессия уже отправлена'; end if;
  if exists (select 1 from public.inventory_items where session_id = p_session_id and actual_qty is null) then
    raise exception 'VALIDATION: введите фактическое количество по всем позициям' using errcode = '22023';
  end if;
  v_stale := public._stale_inventory_items(p_session_id);
  if v_stale is not null then
    raise exception 'RECOUNT_REQUIRED: остатки изменились, пересчитайте: %', v_stale using errcode = 'P0001';
  end if;
  update public.inventory_sessions set status = 'submitted', submitted_at = now() where id = p_session_id;
end $$;

-- Подтверждение руководителем: создаёт корректировки ровно один раз
create or replace function public.confirm_inventory(p_session_id uuid)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_s record; v_it record; v_stale text; v_cnt int := 0; v_delta numeric; v_balance numeric;
begin
  perform public._require_role('manager');
  select * into v_s from public.inventory_sessions where id = p_session_id for update;
  if not found then raise exception 'NOT_FOUND: сессия не найдена' using errcode = 'P0002'; end if;
  if v_s.status = 'confirmed' then
    return jsonb_build_object('already_confirmed', true, 'adjustments', 0);
  end if;
  if v_s.status <> 'submitted' then raise exception 'INVALID_STATUS: сессия не отправлена на подтверждение'; end if;
  -- блокируем все строки остатков сессии, затем проверяем версии
  perform 1 from public.stock_balances b join public.inventory_items i on i.product_id = b.product_id
   where i.session_id = p_session_id and b.warehouse_id = v_s.warehouse_id
   order by b.id for update of b;
  v_stale := public._stale_inventory_items(p_session_id);
  if v_stale is not null then
    raise exception 'RECOUNT_REQUIRED: остатки изменились после пересчёта: %', v_stale using errcode = 'P0001';
  end if;
  for v_it in select * from public.inventory_items where session_id = p_session_id and difference <> 0 loop
    v_delta := v_it.actual_qty - v_it.expected_qty;
    v_balance := public._apply_delta(v_it.product_id, v_s.warehouse_id, v_delta);
    insert into public.stock_movements(operation_id, type, product_id, warehouse_id, quantity, direction,
        balance_after, inventory_session_id, reason, created_by)
    values (public._derived_op(p_session_id, v_it.id::text), 'adjustment', v_it.product_id, v_s.warehouse_id,
        abs(v_delta), sign(v_delta)::smallint, v_balance, p_session_id,
        'Инвентаризация ' || v_s.number || case when v_delta > 0 then ': излишек' else ': недостача' end, auth.uid());
    v_cnt := v_cnt + 1;
  end loop;
  update public.inventory_sessions set status = 'confirmed', confirmed_by = auth.uid(), confirmed_at = now()
   where id = p_session_id;
  perform public.write_audit('confirm', 'inventory_sessions', p_session_id::text, jsonb_build_object('adjustments', v_cnt));
  return jsonb_build_object('already_confirmed', false, 'adjustments', v_cnt);
end $$;

create or replace function public.cancel_inventory(p_session_id uuid)
returns void language plpgsql security definer set search_path = public as $$
declare v_s record;
begin
  perform public._require_role('storekeeper', 'manager');
  select * into v_s from public.inventory_sessions where id = p_session_id for update;
  perform public._require_wh(v_s.warehouse_id);
  if v_s.status not in ('draft','submitted') then raise exception 'INVALID_STATUS: сессию нельзя отменить'; end if;
  update public.inventory_sessions set status = 'cancelled' where id = p_session_id;
end $$;

-- ---------- Администрирование ----------
create or replace function public.admin_update_user(p_user_id uuid, p_role text, p_is_active boolean,
  p_full_name text default null, p_position text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  perform public._require_role('manager');
  if p_user_id = auth.uid() and (p_role <> 'manager' or not p_is_active) then
    raise exception 'VALIDATION: нельзя понизить или отключить самого себя' using errcode = '22023';
  end if;
  update public.profiles
     set role = p_role, is_active = p_is_active,
         full_name = coalesce(nullif(trim(p_full_name), ''), full_name),
         position = coalesce(p_position, position)
   where id = p_user_id;
  if not found then raise exception 'NOT_FOUND: пользователь не найден' using errcode = 'P0002'; end if;
end $$;

create or replace function public.admin_set_warehouse_access(p_user_id uuid, p_warehouse_ids uuid[])
returns void language plpgsql security definer set search_path = public as $$
begin
  perform public._require_role('manager');
  delete from public.warehouse_access where user_id = p_user_id and not (warehouse_id = any(p_warehouse_ids));
  insert into public.warehouse_access(user_id, warehouse_id)
  select p_user_id, unnest(p_warehouse_ids) on conflict do nothing;
  perform public.write_audit('warehouse_access', 'profiles', p_user_id::text, jsonb_build_object('warehouses', p_warehouse_ids));
end $$;
