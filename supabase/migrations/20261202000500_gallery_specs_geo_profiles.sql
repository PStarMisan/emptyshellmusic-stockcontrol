-- =====================================================================
-- 0005: галерея товаров, характеристики, координаты складов и поставщиков,
--       трекинг поставок, аватарки сотрудников, должность меняет только руководитель
-- =====================================================================

-- ---------- Характеристики товара ----------
alter table public.products
  add column if not exists specs           jsonb not null default '[]'::jsonb,   -- [{"k": "Мензура", "v": "650 мм"}, ...]
  add column if not exists weight_kg       numeric(8,2) check (weight_kg is null or weight_kg >= 0),
  add column if not exists dimensions_cm   text,                                   -- «Д × Ш × В»
  add column if not exists country         text,
  add column if not exists warranty_months int check (warranty_months is null or warranty_months between 0 and 120);

alter table public.products drop constraint if exists products_specs_is_array;
alter table public.products add constraint products_specs_is_array check (jsonb_typeof(specs) = 'array');

-- ---------- Галерея: несколько фото на товар ----------
create table if not exists public.product_images (
  id          uuid primary key default gen_random_uuid(),
  product_id  uuid not null references public.products(id) on delete cascade,
  path        text not null,                 -- путь в бакете product-images
  caption     text,
  sort_order  int  not null default 0,
  created_at  timestamptz not null default now(),
  unique (product_id, path)
);
create index if not exists product_images_product_idx on public.product_images(product_id, sort_order);

alter table public.product_images enable row level security;
drop policy if exists product_images_select on public.product_images;
drop policy if exists product_images_write on public.product_images;
create policy product_images_select on public.product_images for select to authenticated using (true);
create policy product_images_write on public.product_images for all to authenticated
  using (public.is_role('manager','buyer')) with check (public.is_role('manager','buyer'));
grant select, insert, update, delete on public.product_images to authenticated;

-- ---------- Геоданные: склады и поставщики на карте ----------
alter table public.warehouses
  add column if not exists lat double precision check (lat is null or lat between -90 and 90),
  add column if not exists lng double precision check (lng is null or lng between -180 and 180);
alter table public.suppliers
  add column if not exists city text,
  add column if not exists lat  double precision check (lat is null or lat between -90 and 90),
  add column if not exists lng  double precision check (lng is null or lng between -180 and 180);

-- ---------- Трекинг поставки ----------
alter table public.purchase_orders
  add column if not exists carrier     text,
  add column if not exists tracking_no text;
grant update (carrier, tracking_no) on public.purchase_orders to authenticated;

-- ---------- Профиль: стаж; должность — только руководитель ----------
alter table public.profiles add column if not exists hired_at date;

create or replace function public.protect_profile() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and coalesce(public.app_role(), '') <> 'manager' then
    if new.role is distinct from old.role or new.is_active is distinct from old.is_active
       or new.email is distinct from old.email or new.id is distinct from old.id then
      raise exception 'FORBIDDEN: роль, статус и email меняет только руководитель' using errcode = '42501';
    end if;
    if new.position is distinct from old.position or new.hired_at is distinct from old.hired_at then
      raise exception 'FORBIDDEN: должность меняет только руководитель' using errcode = '42501';
    end if;
  end if;
  new.updated_at := now();
  return new;
end $$;
grant update (hired_at) on public.profiles to authenticated;   -- проверяется триггером

-- ---------- Storage: аватарки ----------
-- Публичное чтение; загружать и менять можно только файлы в своей папке avatars/<uid>/...
insert into storage.buckets (id, name, public) values ('avatars', 'avatars', true)
on conflict (id) do nothing;

drop policy if exists "avatars read" on storage.objects;
drop policy if exists "avatars upload own" on storage.objects;
drop policy if exists "avatars update own" on storage.objects;
drop policy if exists "avatars delete own" on storage.objects;
create policy "avatars read" on storage.objects for select
  using (bucket_id = 'avatars');
create policy "avatars upload own" on storage.objects for insert to authenticated
  with check (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "avatars update own" on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "avatars delete own" on storage.objects for delete to authenticated
  using (bucket_id = 'avatars' and (storage.foldername(name))[1] = auth.uid()::text);

-- ---------- Realtime: профили (аватарка/должность обновляются у всех) ----------
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables
                      where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'profiles') then
    alter publication supabase_realtime add table public.profiles;
  end if;
end $$;
