#!/usr/bin/env bash
# Приёмочный сценарий «Одновременное списание»: остаток 10, два параллельных запроса по 7.
# Ожидается: один успешен, второй отклонён (INSUFFICIENT_STOCK), остаток 3.
set -euo pipefail
PSQL=${PSQL:-"psql -h /tmp/pg -U postgres -d esm -v ON_ERROR_STOP=1 -qtA"}
PID='99999999-0000-4000-8000-0000000000c1'

$PSQL <<SQL
set session_replication_role = replica;
delete from public.stock_movements where product_id = '$PID';
delete from public.stock_balances where product_id = '$PID';
delete from public.products where id = '$PID';
set session_replication_role = origin;
insert into public.products(id, sku, barcode, name, category_id, unit)
values ('$PID', 'TEST-CONC', '2999999999986', 'Тест конкуренции', (select id from public.categories limit 1), 'pcs');
insert into public.stock_balances(product_id, warehouse_id, quantity)
values ('$PID', (select id from public.warehouses where code='MAIN'), 10);
SQL

run() {
  $PSQL <<SQL 2>&1 || true
begin;
select set_config('request.jwt.claim.sub', (select id::text from auth.users where email='storekeeper1@emptyshell.test'), true);
set local role authenticated;
select public.stock_operation(gen_random_uuid(), 'writeoff', '$PID',
  (select id from public.warehouses where code='MAIN'), 7, p_reason => 'Параллельный тест')->>'balance_after';
select pg_sleep(0.5);
commit;
SQL
}
run > /tmp/conc1.log & run > /tmp/conc2.log & wait
cat /tmp/conc1.log /tmp/conc2.log
LEFT=$($PSQL -c "select trim_scale(quantity) from public.stock_balances where product_id='$PID'")
OK=$(grep -h -c -E '^3(\.0+)?$' /tmp/conc1.log /tmp/conc2.log | awk "{s+=\$1} END{print s}")
ERR=$(grep -h -c 'INSUFFICIENT_STOCK' /tmp/conc1.log /tmp/conc2.log | awk "{s+=\$1} END{print s}")
$PSQL -c "set session_replication_role = replica; delete from public.stock_movements where product_id='$PID'; delete from public.stock_balances where product_id='$PID'; delete from public.products where id='$PID';" >/dev/null
echo "остаток=$LEFT успешных=$OK отклонённых=$ERR"
[[ "$LEFT" == "3" && "$OK" == "1" && "$ERR" == "1" ]] && echo "CONCURRENCY: PASSED" || { echo "CONCURRENCY: FAILED"; exit 1; }
