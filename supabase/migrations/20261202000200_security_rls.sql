-- =====================================================================
-- 0002: роли, триггеры защиты, RLS-политики, права
-- =====================================================================

-- ---------- Вспомогательные функции ----------
create or replace function public.app_role() returns text
language sql stable security definer set search_path = public as $$
  select role from public.profiles where id = auth.uid() and is_active
$$;

create or replace function public.is_role(variadic roles text[]) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(public.app_role() = any(roles), false)
$$;

-- Доступ к складу: руководитель и снабженец видят все склады,
-- кладовщики и сотрудники — только выданные им в warehouse_access.
create or replace function public.has_warehouse_access(p_warehouse uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select case
    when public.app_role() in ('manager','buyer') then true
    when public.app_role() in ('storekeeper','employee') then exists (
      select 1 from public.warehouse_access wa
      where wa.user_id = auth.uid() and wa.warehouse_id = p_warehouse)
    else false end
$$;

create or replace function public.write_audit(p_action text, p_entity text, p_entity_id text, p_details jsonb default '{}'::jsonb)
returns void language sql security definer set search_path = public as $$
  insert into public.audit_log(actor_id, action, entity, entity_id, details)
  values (auth.uid(), p_action, p_entity, p_entity_id, coalesce(p_details, '{}'::jsonb));
$$;

-- ---------- Профиль при регистрации ----------
-- Любой зарегистрировавшийся получает роль «Сотрудник». Роль из метаданных
-- НЕ используется — иначе можно было бы зарегистрироваться руководителем.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles(id, email, full_name, role)
  values (new.id, coalesce(new.email, ''),
          coalesce(new.raw_user_meta_data->>'full_name', split_part(coalesce(new.email,''), '@', 1)),
          'employee')
  on conflict (id) do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Роль и активность нельзя менять из обычного профиля
create or replace function public.protect_profile() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and coalesce(public.app_role(), '') <> 'manager' then
    if new.role is distinct from old.role or new.is_active is distinct from old.is_active
       or new.email is distinct from old.email or new.id is distinct from old.id then
      raise exception 'FORBIDDEN: роль, статус и email меняет только руководитель' using errcode = '42501';
    end if;
  end if;
  new.updated_at := now();
  return new;
end $$;
create trigger profiles_protect before update on public.profiles
  for each row execute function public.protect_profile();

-- Проведённые движения нельзя изменять и удалять
create or replace function public.forbid_change() returns trigger
language plpgsql as $$
begin
  raise exception 'IMMUTABLE: проведённые записи (%) нельзя изменять или удалять', tg_table_name
    using errcode = '42501';
end $$;
create trigger stock_movements_immutable before update or delete on public.stock_movements
  for each row execute function public.forbid_change();
create trigger audit_log_immutable before update or delete on public.audit_log
  for each row execute function public.forbid_change();

create or replace function public.touch_updated_at() returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end $$;
create trigger products_touch before update on public.products for each row execute function public.touch_updated_at();

-- Аудит изменений справочников
create or replace function public.audit_row() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.audit_log(actor_id, action, entity, entity_id, details)
  values (auth.uid(), lower(tg_op), tg_table_name,
          coalesce((case when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end)->>'id',
                   (case when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end)->>'product_id'),
          case when tg_op = 'UPDATE' then jsonb_build_object('old', to_jsonb(old), 'new', to_jsonb(new))
               when tg_op = 'DELETE' then to_jsonb(old) else to_jsonb(new) end);
  return coalesce(new, old);
end $$;
create trigger audit_products after insert or update or delete on public.products for each row execute function public.audit_row();
create trigger audit_product_costs after insert or update or delete on public.product_costs for each row execute function public.audit_row();
create trigger audit_profiles after update on public.profiles for each row execute function public.audit_row();
create trigger audit_warehouses after insert or update or delete on public.warehouses for each row execute function public.audit_row();
create trigger audit_suppliers after insert or update or delete on public.suppliers for each row execute function public.audit_row();

-- ---------- RLS ----------
alter table public.profiles           enable row level security;
alter table public.warehouses         enable row level security;
alter table public.warehouse_access   enable row level security;
alter table public.categories         enable row level security;
alter table public.units              enable row level security;
alter table public.products           enable row level security;
alter table public.product_costs      enable row level security;
alter table public.stock_balances     enable row level security;
alter table public.stock_movements    enable row level security;
alter table public.suppliers          enable row level security;
alter table public.purchase_orders    enable row level security;
alter table public.purchase_items     enable row level security;
alter table public.requests           enable row level security;
alter table public.request_items      enable row level security;
alter table public.inventory_sessions enable row level security;
alter table public.inventory_items    enable row level security;
alter table public.audit_log          enable row level security;

-- Профили: все сотрудники видят имена коллег (авторы операций, получатели);
-- редактировать можно только свой профиль (роль защищена триггером).
create policy profiles_select on public.profiles for select to authenticated using (true);
create policy profiles_update_own on public.profiles for update to authenticated
  using (id = auth.uid() or public.is_role('manager'))
  with check (id = auth.uid() or public.is_role('manager'));

create policy warehouses_select on public.warehouses for select to authenticated using (true);
create policy warehouses_write on public.warehouses for all to authenticated
  using (public.is_role('manager')) with check (public.is_role('manager'));

create policy wa_select on public.warehouse_access for select to authenticated
  using (user_id = auth.uid() or public.is_role('manager'));
create policy wa_write on public.warehouse_access for all to authenticated
  using (public.is_role('manager')) with check (public.is_role('manager'));

create policy categories_select on public.categories for select to authenticated using (true);
create policy categories_write on public.categories for all to authenticated
  using (public.is_role('manager','buyer')) with check (public.is_role('manager','buyer'));

create policy units_select on public.units for select to authenticated using (true);

create policy products_select on public.products for select to authenticated using (true);
create policy products_insert on public.products for insert to authenticated
  with check (public.is_role('manager','buyer'));
create policy products_update on public.products for update to authenticated
  using (public.is_role('manager','buyer')) with check (public.is_role('manager','buyer'));

-- Закупочные цены: только руководитель и снабженец
create policy costs_select on public.product_costs for select to authenticated
  using (public.is_role('manager','buyer'));
create policy costs_write on public.product_costs for all to authenticated
  using (public.is_role('manager','buyer')) with check (public.is_role('manager','buyer'));

-- Остатки: чтение по доступным складам; изменение — только через RPC
create policy balances_select on public.stock_balances for select to authenticated
  using (public.has_warehouse_access(warehouse_id));

-- Движения: руководитель/снабженец — всё; кладовщик — свои склады;
-- сотрудник — только выданное ему (своя история). Вставка — только RPC.
create policy movements_select on public.stock_movements for select to authenticated
  using (
    public.is_role('manager','buyer')
    or (public.is_role('storekeeper') and (public.has_warehouse_access(warehouse_id)
        or (to_warehouse_id is not null and public.has_warehouse_access(to_warehouse_id))))
    or (public.is_role('employee') and recipient_id = auth.uid())
  );

create policy suppliers_select on public.suppliers for select to authenticated
  using (public.is_role('manager','buyer','storekeeper'));
create policy suppliers_write on public.suppliers for all to authenticated
  using (public.is_role('manager','buyer')) with check (public.is_role('manager','buyer'));

create policy po_select on public.purchase_orders for select to authenticated
  using (public.is_role('manager','buyer')
         or (public.is_role('storekeeper') and public.has_warehouse_access(warehouse_id)));
-- Позиции заказов содержат закупочные цены → только руководитель и снабженец.
-- Кладовщик получает позиции для приёмки через RPC без цен.
create policy pi_select on public.purchase_items for select to authenticated
  using (public.is_role('manager','buyer'));

-- Заявки: сотрудник видит только свои
create policy requests_select on public.requests for select to authenticated
  using (employee_id = auth.uid()
         or public.is_role('manager','buyer')
         or (public.is_role('storekeeper') and public.has_warehouse_access(warehouse_id)));
create policy request_items_select on public.request_items for select to authenticated
  using (exists (select 1 from public.requests r where r.id = request_id));

create policy inv_select on public.inventory_sessions for select to authenticated
  using (public.is_role('manager')
         or (public.is_role('storekeeper') and public.has_warehouse_access(warehouse_id)));
create policy inv_items_select on public.inventory_items for select to authenticated
  using (exists (select 1 from public.inventory_sessions s where s.id = session_id));

create policy audit_select on public.audit_log for select to authenticated
  using (public.is_role('manager'));

-- ---------- Права ----------
revoke all on all tables in schema public from anon;
revoke all on all sequences in schema public from anon;
revoke insert, update, delete, truncate on all tables in schema public from authenticated;
grant select on all tables in schema public to authenticated;
grant insert, update on public.products, public.product_costs, public.categories,
  public.suppliers, public.warehouses to authenticated;
grant delete on public.warehouse_access, public.categories to authenticated;
grant insert on public.warehouse_access to authenticated;
grant update (full_name, phone, position, avatar_url) on public.profiles to authenticated;
grant update (role, is_active) on public.profiles to authenticated;  -- проверяется триггером
