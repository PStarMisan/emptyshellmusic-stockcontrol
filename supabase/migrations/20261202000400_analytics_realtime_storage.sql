-- =====================================================================
-- 0004: аналитика, рекомендации по закупкам, Realtime, Storage, права на функции
-- Аналитические функции — SECURITY INVOKER: к ним применяется RLS вызывающего.
-- =====================================================================

create or replace function public.local_date(p_ts timestamptz) returns date
language sql immutable as $$ select (p_ts at time zone 'Asia/Almaty')::date $$;

-- Закуп = max(0, средний расход × период + страховой запас − остаток − ожидаемое поступление)
-- Для штучных товаров — округление вверх.
create or replace function public.calc_purchase_qty(p_avg_daily numeric, p_period numeric, p_safety numeric,
  p_stock numeric, p_expected numeric, p_discrete boolean) returns numeric
language sql immutable as $$
  select case when p_discrete then ceil(v) else round(v, 3) end
    from (select greatest(0, coalesce(p_avg_daily,0) * coalesce(p_period,0) + coalesce(p_safety,0)
                             - coalesce(p_stock,0) - coalesce(p_expected,0)) as v) t
$$;

-- Средний дневной расход = (выдачи + списания за 30 календарных дней) / 30.
-- Дни без расхода учитываются (делим всегда на 30); перемещения расходом не считаются.
create or replace function public.purchase_recommendations(p_warehouse_id uuid default null,
  p_period int default 7, p_only_needed boolean default true)
returns table(product_id uuid, sku text, name text, unit text, category_name text, image_path text,
  consumption text, stock numeric, min_quantity numeric, avg_daily numeric, safety_stock numeric,
  expected_in numeric, recommended numeric, last_price numeric)
language sql stable security invoker set search_path = public as $$
  with cons as (
    select m.product_id, sum(m.quantity) as q
      from public.stock_movements m
     where m.type in ('issue','writeoff')
       and public.local_date(m.created_at) >= public.local_date(now()) - 29
       and (p_warehouse_id is null or m.warehouse_id = p_warehouse_id)
     group by m.product_id),
  st as (
    select b.product_id, sum(b.quantity) as s, sum(b.min_quantity) as mn
      from public.stock_balances b
     where p_warehouse_id is null or b.warehouse_id = p_warehouse_id
     group by b.product_id),
  ex as (
    select pi.product_id, sum(pi.quantity - pi.received_quantity) as e
      from public.purchase_items pi join public.purchase_orders po on po.id = pi.order_id
     where po.status in ('ordered','partial')
       and (p_warehouse_id is null or po.warehouse_id = p_warehouse_id)
     group by pi.product_id),
  calc as (
    select p.id, p.sku, p.name, p.unit, c.name as cat, p.image_path, p.consumption,
           coalesce(st.s, 0) as stock, coalesce(st.mn, 0) as mn,
           round(coalesce(cons.q, 0) / 30.0, 3) as avg_daily,
           p.safety_stock, coalesce(ex.e, 0) as expected_in,
           public.calc_purchase_qty(coalesce(cons.q, 0) / 30.0, p_period, p.safety_stock,
                                    coalesce(st.s, 0), coalesce(ex.e, 0), u.is_discrete) as rec,
           pc.purchase_price
      from public.products p
      join public.units u on u.code = p.unit
      join public.categories c on c.id = p.category_id
      left join st on st.product_id = p.id
      left join cons on cons.product_id = p.id
      left join ex on ex.product_id = p.id
      left join public.product_costs pc on pc.product_id = p.id
     where p.is_active and (st.product_id is not null or cons.product_id is not null))
  select id, sku, name, unit, cat, image_path, consumption, stock, mn, avg_daily, safety_stock,
         expected_in, rec, purchase_price
    from calc
   where not p_only_needed or rec > 0
   order by rec * coalesce(purchase_price, 1) desc, name
$$;

create or replace function public.dashboard_kpi(p_warehouse_id uuid default null)
returns jsonb language sql stable security invoker set search_path = public as $$
  select jsonb_build_object(
    'stock_value', coalesce((select sum(b.quantity * pc.purchase_price)
                               from public.stock_balances b join public.product_costs pc on pc.product_id = b.product_id
                              where p_warehouse_id is null or b.warehouse_id = p_warehouse_id), 0),
    'retail_value', coalesce((select sum(b.quantity * p.sale_price)
                               from public.stock_balances b join public.products p on p.id = b.product_id
                              where p_warehouse_id is null or b.warehouse_id = p_warehouse_id), 0),
    'positions', (select count(distinct b.product_id) from public.stock_balances b
                   where b.quantity > 0 and (p_warehouse_id is null or b.warehouse_id = p_warehouse_id)),
    'deficit', (select count(*) from public.stock_balances b
                 where b.quantity > 0 and b.quantity < b.min_quantity
                   and (p_warehouse_id is null or b.warehouse_id = p_warehouse_id)),
    'out_of_stock', (select count(*) from public.stock_balances b
                      where b.quantity = 0 and (p_warehouse_id is null or b.warehouse_id = p_warehouse_id)),
    'movements_today', (select count(*) from public.stock_movements m
                         where public.local_date(m.created_at) = public.local_date(now())
                           and (p_warehouse_id is null or m.warehouse_id = p_warehouse_id or m.to_warehouse_id = p_warehouse_id)),
    'pending_requests', (select count(*) from public.requests r
                          where r.status in ('new','approved') and (p_warehouse_id is null or r.warehouse_id = p_warehouse_id)),
    'open_orders', (select count(*) from public.purchase_orders po
                     where po.status in ('ordered','partial') and (p_warehouse_id is null or po.warehouse_id = p_warehouse_id)),
    'pending_inventories', (select count(*) from public.inventory_sessions s
                             where s.status = 'submitted' and (p_warehouse_id is null or s.warehouse_id = p_warehouse_id))
  )
$$;

-- Движение по дням: приход (поступления, возвраты, излишки, перемещения на склад)
-- и расход (выдачи, списания, недостачи, перемещения со склада).
-- Без фильтра склада перемещения не учитываются — они внутренние.
create or replace function public.movement_chart(p_warehouse_id uuid default null, p_days int default 7,
  p_to date default null)
returns table(day date, incoming numeric, outgoing numeric, operations bigint)
language sql stable security invoker set search_path = public as $$
  with days as (
    select generate_series(coalesce(p_to, public.local_date(now())) - (greatest(p_days,1) - 1),
                           coalesce(p_to, public.local_date(now())), interval '1 day')::date as d),
  m as (
    select public.local_date(created_at) as d, type, quantity, direction, warehouse_id, to_warehouse_id
      from public.stock_movements
     where public.local_date(created_at) between coalesce(p_to, public.local_date(now())) - (greatest(p_days,1) - 1)
                                             and coalesce(p_to, public.local_date(now()))
       and (p_warehouse_id is null or warehouse_id = p_warehouse_id or to_warehouse_id = p_warehouse_id))
  select days.d,
    coalesce(sum(case
      when m.type in ('receipt','return') then m.quantity
      when m.type = 'adjustment' and m.direction > 0 then m.quantity
      when m.type = 'transfer' and p_warehouse_id is not null and m.to_warehouse_id = p_warehouse_id then m.quantity
      else 0 end), 0),
    coalesce(sum(case
      when m.type in ('issue','writeoff') then m.quantity
      when m.type = 'adjustment' and m.direction < 0 then m.quantity
      when m.type = 'transfer' and p_warehouse_id is not null and m.warehouse_id = p_warehouse_id then m.quantity
      else 0 end), 0),
    count(m.type)
  from days left join m on m.d = days.d
  group by days.d order by days.d
$$;

-- Расход по категориям за период (для круговой диаграммы)
create or replace function public.consumption_by_category(p_warehouse_id uuid default null, p_days int default 30)
returns table(category_name text, color text, quantity numeric, operations bigint)
language sql stable security invoker set search_path = public as $$
  select c.name, c.color, sum(m.quantity), count(*)
    from public.stock_movements m
    join public.products p on p.id = m.product_id
    join public.categories c on c.id = p.category_id
   where m.type in ('issue','writeoff')
     and public.local_date(m.created_at) >= public.local_date(now()) - (p_days - 1)
     and (p_warehouse_id is null or m.warehouse_id = p_warehouse_id)
   group by c.name, c.color order by 3 desc
$$;

-- ---------- Realtime ----------
do $$
declare t text;
begin
  foreach t in array array['stock_balances','stock_movements','requests','purchase_orders',
                           'inventory_sessions','inventory_items','products'] loop
    if not exists (select 1 from pg_publication_tables
                    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

-- ---------- Storage ----------
insert into storage.buckets (id, name, public) values
  ('product-images', 'product-images', true),
  ('attachments', 'attachments', false)
on conflict (id) do nothing;

drop policy if exists "product images read" on storage.objects;
drop policy if exists "product images write" on storage.objects;
drop policy if exists "product images update" on storage.objects;
drop policy if exists "product images delete" on storage.objects;
drop policy if exists "attachments read" on storage.objects;
drop policy if exists "attachments upload" on storage.objects;

create policy "product images read" on storage.objects for select
  using (bucket_id = 'product-images');
create policy "product images write" on storage.objects for insert to authenticated
  with check (bucket_id = 'product-images' and public.is_role('manager','buyer'));
create policy "product images update" on storage.objects for update to authenticated
  using (bucket_id = 'product-images' and public.is_role('manager','buyer'));
create policy "product images delete" on storage.objects for delete to authenticated
  using (bucket_id = 'product-images' and public.is_role('manager','buyer'));
-- Накладные и фото к операциям: загрузка кладовщиком/снабженцем/руководителем
create policy "attachments read" on storage.objects for select to authenticated
  using (bucket_id = 'attachments' and public.is_role('manager','storekeeper','buyer'));
create policy "attachments upload" on storage.objects for insert to authenticated
  with check (bucket_id = 'attachments' and public.is_role('manager','storekeeper','buyer'));

-- ---------- Права на функции ----------
revoke execute on all functions in schema public from public, anon;
grant execute on all functions in schema public to authenticated;
revoke execute on function public._require_role(text[]), public._require_wh(uuid), public._check_qty(uuid, numeric),
  public._lock_balance(uuid, uuid), public._apply_delta(uuid, uuid, numeric), public._derived_op(uuid, text),
  public._existing_op(uuid), public._stale_inventory_items(uuid), public.write_audit(text, text, text, jsonb),
  public.handle_new_user(), public.protect_profile(), public.forbid_change(), public.audit_row(),
  public.touch_updated_at()
  from authenticated;

-- ---------- Контроль согласованности ----------
-- Возвращает строки, где сумма всех движений не равна текущему остатку.
create or replace function public.check_stock_consistency()
returns table(product_id uuid, warehouse_id uuid, balance numeric, from_movements numeric)
language sql stable security invoker set search_path = public as $$
  with eff as (
    select m.product_id, m.warehouse_id as wh,
           case when m.type in ('receipt','return') then m.quantity
                when m.type in ('issue','writeoff','transfer') then -m.quantity
                when m.type = 'adjustment' then m.direction * m.quantity end as d
      from public.stock_movements m
    union all
    select m.product_id, m.to_warehouse_id, m.quantity from public.stock_movements m where m.type = 'transfer'),
  agg as (select product_id, wh, sum(d) as s from eff group by 1, 2)
  select coalesce(b.product_id, a.product_id), coalesce(b.warehouse_id, a.wh), coalesce(b.quantity, 0), coalesce(a.s, 0)
    from public.stock_balances b full join agg a on a.product_id = b.product_id and a.wh = b.warehouse_id
   where coalesce(b.quantity, 0) <> coalesce(a.s, 0)
$$;
grant execute on function public.check_stock_consistency() to authenticated;
