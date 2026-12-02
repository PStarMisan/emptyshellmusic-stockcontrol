-- =====================================================================
-- Приёмочные испытания на уровне БД (локально: supabase/test/run_local.sh).
-- Работают на seed-данных; выполняются от имени тестовых пользователей
-- через роль authenticated и JWT-claim sub. Все изменения откатываются.
-- =====================================================================
\set ON_ERROR_STOP on
begin;

create or replace function pg_temp.login(p_email text) returns void language plpgsql as $$
declare v uuid;
begin
  reset role;
  select id into v from auth.users where email = p_email;
  perform set_config('request.jwt.claim.sub', v::text, true);
  execute 'set local role authenticated';
end $$;

create or replace function pg_temp.ok(p_cond boolean, p_name text) returns void language plpgsql as $$
begin
  if not coalesce(p_cond, false) then raise exception 'FAIL: %', p_name; end if;
  raise notice 'OK: %', p_name;
end $$;

-- Подготовка: тестовый товар с остатком 10 на MAIN и 20 на SHOP
reset role;
insert into public.products(id, sku, barcode, name, category_id, unit, min_stock)
select '99999999-0000-4000-8000-000000000001', 'TEST-001', '2999999999993', 'Тестовый товар',
       (select id from public.categories limit 1), 'pcs', 1;
insert into public.stock_balances(product_id, warehouse_id, quantity)
select '99999999-0000-4000-8000-000000000001', id, case code when 'MAIN' then 10 else 20 end
  from public.warehouses where code in ('MAIN','SHOP');
-- корректируем историю, чтобы проверка согласованности оставалась валидной
insert into public.stock_movements(operation_id, type, product_id, warehouse_id, quantity, reason)
select gen_random_uuid(), 'receipt', '99999999-0000-4000-8000-000000000001', id,
       case code when 'MAIN' then 10 else 20 end, 'Тест' from public.warehouses where code in ('MAIN','SHOP');

-- 1. Повтор запроса: один operation_id дважды → одно движение
select pg_temp.login('manager@emptyshell.test');
select public.stock_operation('aaaaaaaa-0000-4000-8000-000000000001', 'writeoff',
  '99999999-0000-4000-8000-000000000001', (select id from public.warehouses where code='MAIN'), 2,
  p_reason => 'Тест повтора');
select pg_temp.ok((public.stock_operation('aaaaaaaa-0000-4000-8000-000000000001', 'writeoff',
  '99999999-0000-4000-8000-000000000001', (select id from public.warehouses where code='MAIN'), 2,
  p_reason => 'Тест повтора')->>'duplicate')::boolean, 'повторный operation_id помечен как duplicate');
select pg_temp.ok((select count(*) from public.stock_movements
  where operation_id = 'aaaaaaaa-0000-4000-8000-000000000001') = 1, 'движение создано один раз');
select pg_temp.ok((select quantity from public.stock_balances b join public.warehouses w on w.id=b.warehouse_id
  where product_id='99999999-0000-4000-8000-000000000001' and w.code='MAIN') = 8, 'остаток уменьшен один раз (10→8)');

-- 2. Отрицательный остаток запрещён
do $$ begin
  perform public.stock_operation(gen_random_uuid(), 'issue', '99999999-0000-4000-8000-000000000001',
    (select id from public.warehouses where code='MAIN'), 9, p_recipient_name => 'Тест');
  raise exception 'FAIL: выдача сверх остатка прошла';
exception when others then
  if sqlerrm not like 'INSUFFICIENT_STOCK%' then raise; end if;
  raise notice 'OK: выдача сверх остатка отклонена (%)', sqlerrm;
end $$;

-- 3. Перемещение: 20 с SHOP на MAIN атомарно; при ошибке обе части отменяются
select public.stock_operation(gen_random_uuid(), 'transfer', '99999999-0000-4000-8000-000000000001',
  (select id from public.warehouses where code='SHOP'), 20, p_to_warehouse_id => (select id from public.warehouses where code='MAIN'));
select pg_temp.ok((select string_agg(w.code||'='||trim_scale(quantity), ',' order by w.code) from public.stock_balances b
  join public.warehouses w on w.id=b.warehouse_id where product_id='99999999-0000-4000-8000-000000000001') = 'MAIN=28,SHOP=0',
  'перемещение 20: MAIN 8→28, SHOP 20→0');
do $$ begin
  perform public.stock_operation(gen_random_uuid(), 'transfer', '99999999-0000-4000-8000-000000000001',
    (select id from public.warehouses where code='SHOP'), 5, p_to_warehouse_id => (select id from public.warehouses where code='MAIN'));
  raise exception 'FAIL: перемещение с пустого склада прошло';
exception when others then
  if sqlerrm not like 'INSUFFICIENT_STOCK%' then raise; end if;
end $$;
select pg_temp.ok((select string_agg(w.code||'='||trim_scale(quantity), ',' order by w.code) from public.stock_balances b
  join public.warehouses w on w.id=b.warehouse_id where product_id='99999999-0000-4000-8000-000000000001') = 'MAIN=28,SHOP=0',
  'неудачное перемещение ничего не изменило');

-- 4. Проведённые движения нельзя изменить/удалить
reset role;
do $$ begin
  update public.stock_movements set quantity = 1 where operation_id = 'aaaaaaaa-0000-4000-8000-000000000001';
  raise exception 'FAIL: движение изменено';
exception when others then
  if sqlerrm not like 'IMMUTABLE%' then raise; end if;
  raise notice 'OK: изменение проведённого движения запрещено';
end $$;

-- 5. Рекомендация по закупке: пример из задания 12×7 + 10 − 35 − 20 = 39
select pg_temp.ok(public.calc_purchase_qty(12, 7, 10, 35, 20, true) = 39, 'формула закупки = 39');
select pg_temp.ok(public.calc_purchase_qty(0.4, 7, 1, 35, 0, true) = 0, 'рекомендация не бывает отрицательной');
select pg_temp.ok(public.calc_purchase_qty(1.1, 7, 0, 0, 0, true) = 8, 'штучные — округление вверх');

-- 6. Инвентаризация: подтверждение создаёт корректировку один раз
select pg_temp.login('storekeeper1@emptyshell.test');
create temp table t_inv as select public.create_inventory_session((select id from public.warehouses where code='MAIN'),
  array['99999999-0000-4000-8000-000000000001'::uuid]) as id;
select public.save_inventory_count(i.id, 25) from public.inventory_items i where session_id = (select id from t_inv);
select public.submit_inventory((select id from t_inv));
select pg_temp.login('manager@emptyshell.test');
select pg_temp.ok((public.confirm_inventory((select id from t_inv))->>'adjustments')::int = 1, 'создана 1 корректировка (28→25)');
select pg_temp.ok((public.confirm_inventory((select id from t_inv))->>'already_confirmed')::boolean, 'повторное подтверждение не меняет остатки');
select pg_temp.ok((select quantity from public.stock_balances b join public.warehouses w on w.id=b.warehouse_id
  where product_id='99999999-0000-4000-8000-000000000001' and w.code='MAIN') = 25, 'остаток после инвентаризации = 25');

-- 6b. Изменение остатка во время пересчёта требует повторного пересчёта
select pg_temp.login('storekeeper1@emptyshell.test');
create temp table t_inv2 as select public.create_inventory_session((select id from public.warehouses where code='MAIN'),
  array['99999999-0000-4000-8000-000000000001'::uuid]) as id;
select public.save_inventory_count(i.id, 25) from public.inventory_items i where session_id = (select id from t_inv2);
select public.stock_operation(gen_random_uuid(), 'receipt', '99999999-0000-4000-8000-000000000001',
  (select id from public.warehouses where code='MAIN'), 1);
do $$ begin
  perform public.submit_inventory((select id from t_inv2));
  raise exception 'FAIL: отправлена устаревшая инвентаризация';
exception when others then
  if sqlerrm not like 'RECOUNT_REQUIRED%' then raise; end if;
  raise notice 'OK: устаревший пересчёт отклонён';
end $$;

-- 7. Заявки: одобрение не списывает, повторная выдача запрещена
select pg_temp.login('employee2@emptyshell.test');
create temp table t_rq as select public.create_request((select id from public.warehouses where code='MAIN'),
  '[{"product_id":"99999999-0000-4000-8000-000000000001","quantity":2}]'::jsonb, 'Тест') as id;
select pg_temp.login('manager@emptyshell.test');
select public.decide_request((select id from t_rq), true);
select pg_temp.ok((select quantity from public.stock_balances b join public.warehouses w on w.id=b.warehouse_id
  where product_id='99999999-0000-4000-8000-000000000001' and w.code='MAIN') = 26, 'одобрение не списывает товар');
select pg_temp.login('storekeeper1@emptyshell.test');
select public.issue_request(gen_random_uuid(), (select id from t_rq));
do $$ begin
  perform public.issue_request(gen_random_uuid(), (select id from t_rq));
  raise exception 'FAIL: заявка выдана дважды';
exception when others then
  if sqlerrm not like 'ALREADY_ISSUED%' then raise; end if;
  raise notice 'OK: повторная выдача заявки запрещена';
end $$;

-- 8. Права: сотрудник не читает цены, чужие заявки и не может проводить операции
select pg_temp.login('employee1@emptyshell.test');
select pg_temp.ok((select count(*) from public.product_costs) = 0, 'сотрудник не видит закупочные цены');
select pg_temp.ok((select count(*) from public.purchase_items) = 0, 'сотрудник не видит позиции закупок');
select pg_temp.ok(not exists (select 1 from public.requests where employee_id <> auth.uid()), 'сотрудник видит только свои заявки');
select pg_temp.ok(not exists (select 1 from public.stock_movements where recipient_id is distinct from auth.uid()), 'сотрудник видит только свою историю');
do $$ begin
  perform public.stock_operation(gen_random_uuid(), 'receipt', '99999999-0000-4000-8000-000000000001',
    (select id from public.warehouses where code='SHOP'), 1);
  raise exception 'FAIL: сотрудник провёл приёмку';
exception when others then
  if sqlerrm not like 'FORBIDDEN%' then raise; end if;
  raise notice 'OK: сотруднику запрещены складские операции';
end $$;
do $$ begin
  update public.profiles set role = 'manager' where id = auth.uid();
  raise exception 'FAIL: сотрудник сменил себе роль';
exception when others then
  if sqlerrm not like 'FORBIDDEN%' then raise; end if;
  raise notice 'OK: роль нельзя сменить из профиля';
end $$;
do $$ begin
  insert into public.stock_movements(operation_id, type, product_id, warehouse_id, quantity)
  values (gen_random_uuid(), 'receipt', '99999999-0000-4000-8000-000000000001', (select id from public.warehouses where code='SHOP'), 1);
  raise exception 'FAIL: прямая вставка движения';
exception when insufficient_privilege then raise notice 'OK: прямая запись движений запрещена';
end $$;
select pg_temp.login('storekeeper2@emptyshell.test');
select pg_temp.ok((select count(*) from public.product_costs) = 0, 'кладовщик не видит закупочные цены');
select pg_temp.ok(not exists (select 1 from public.stock_balances b join public.warehouses w on w.id=b.warehouse_id where w.code <> 'SHOP'),
  'кладовщик видит только свой склад');
do $$ begin
  perform public.stock_operation(gen_random_uuid(), 'receipt', '99999999-0000-4000-8000-000000000001',
    (select id from public.warehouses where code='MAIN'), 1);
  raise exception 'FAIL: операция на чужом складе';
exception when others then
  if sqlerrm not like 'FORBIDDEN%' then raise; end if;
  raise notice 'OK: операция на чужом складе запрещена';
end $$;
select pg_temp.login('buyer@emptyshell.test');
select pg_temp.ok((select count(*) from public.product_costs) > 100, 'снабженец видит закупочные цены');
select pg_temp.ok((select count(*) from public.purchase_recommendations()) > 0, 'есть рекомендации по закупке');

-- 10. Профиль: должность меняет только руководитель, аватарку — сам сотрудник
select pg_temp.login('employee1@emptyshell.test');
update public.profiles set avatar_url = 'avatars/00000000-0000-4000-8000-000000000006/a.jpg', phone = '+7 700 111 22 33'
 where id = auth.uid();
select pg_temp.ok((select phone from public.profiles where id = auth.uid()) = '+7 700 111 22 33', 'сотрудник меняет свой телефон и аватарку');
do $$ begin
  update public.profiles set position = 'Директор' where id = auth.uid();
  raise exception 'FAIL: сотрудник смог сменить себе должность';
exception when others then
  if sqlerrm not like 'FORBIDDEN%' then raise; end if;
  raise notice 'OK: сотрудник не может сменить должность';
end $$;
select pg_temp.login('storekeeper1@emptyshell.test');
do $$ begin
  update public.profiles set position = 'Старший кладовщик' where id = auth.uid();
  raise exception 'FAIL: кладовщик смог сменить себе должность';
exception when others then
  if sqlerrm not like 'FORBIDDEN%' then raise; end if;
  raise notice 'OK: кладовщик не может сменить должность';
end $$;
select pg_temp.login('manager@emptyshell.test');
update public.profiles set position = 'Старший продавец-консультант'
 where email = 'employee1@emptyshell.test';
select pg_temp.ok((select position from public.profiles where email = 'employee1@emptyshell.test') = 'Старший продавец-консультант',
  'руководитель меняет должность сотрудника');
select pg_temp.ok((select count(*) from public.product_images) >= 300, 'у товаров по 3 фото в галерее');
select pg_temp.ok((select count(*) from public.products where jsonb_array_length(specs) >= 3) >= 100, 'у товаров есть характеристики');

-- 9. Согласованность истории
reset role;
select pg_temp.ok((select count(*) from public.check_stock_consistency()) = 0, 'остатки = сумма движений');
select pg_temp.ok((select count(*) from public.stock_balances where quantity < 0) = 0, 'нет отрицательных остатков');

rollback;
\echo 'ACCEPTANCE: ALL PASSED'
