-- =====================================================================
-- Тестовые Auth-аккаунты EmptyShellMusic (12 шт., все 4 роли).
-- Выполнять в Supabase → SQL Editor ПОСЛЕ миграций и ДО 02_seed.sql.
--
-- Пароль НЕ хранится в репозитории: скрипт генерирует случайный пароль
-- и выводит его в результате запроса. Сохраните его — он нужен для
-- Debug-входа (секрет DEBUG_PASSWORD в GitHub и --dart-define локально).
-- Чтобы задать свой пароль, замените NULL в v_password на строку.
-- Повторный запуск обновляет пароль существующих аккаунтов.
-- =====================================================================
create temporary table if not exists _esm_password(value text);
do $$
declare
  v_password text := null;   -- <- можно указать свой пароль
  r record;
begin
  v_password := coalesce(v_password,
    'Esm-' || translate(encode(extensions.gen_random_bytes(9), 'base64'), '+/=', 'xyz') || '!');
  delete from _esm_password;
  insert into _esm_password values (v_password);
  for r in select * from (values
    ('00000000-0000-4000-8000-000000000001'::uuid, 'manager@emptyshell.test', 'Арман Сеитов'),
    ('00000000-0000-4000-8000-000000000002'::uuid, 'storekeeper1@emptyshell.test', 'Данияр Касымов'),
    ('00000000-0000-4000-8000-000000000003'::uuid, 'storekeeper2@emptyshell.test', 'Мария Ковалёва'),
    ('00000000-0000-4000-8000-000000000004'::uuid, 'storekeeper3@emptyshell.test', 'Тимур Ахметов'),
    ('00000000-0000-4000-8000-000000000005'::uuid, 'buyer@emptyshell.test', 'Елена Смирнова'),
    ('00000000-0000-4000-8000-000000000006'::uuid, 'employee1@emptyshell.test', 'Алия Жумабекова'),
    ('00000000-0000-4000-8000-000000000007'::uuid, 'employee2@emptyshell.test', 'Руслан Ибраев'),
    ('00000000-0000-4000-8000-000000000008'::uuid, 'employee3@emptyshell.test', 'Ольга Ли'),
    ('00000000-0000-4000-8000-000000000009'::uuid, 'employee4@emptyshell.test', 'Санжар Тулегенов'),
    ('00000000-0000-4000-8000-000000000010'::uuid, 'employee5@emptyshell.test', 'Карина Абдрахманова'),
    ('00000000-0000-4000-8000-000000000011'::uuid, 'employee6@emptyshell.test', 'Ильяс Мамиров'),
    ('00000000-0000-4000-8000-000000000012'::uuid, 'employee7@emptyshell.test', 'Дарья Петренко')
  ) as t(id, email, full_name) loop
    if exists (select 1 from auth.users where id = r.id) then
      update auth.users set encrypted_password = extensions.crypt(v_password, extensions.gen_salt('bf')),
             updated_at = now() where id = r.id;
    else
      insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
        raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
        confirmation_token, email_change, email_change_token_new, recovery_token)
      values ('00000000-0000-0000-0000-000000000000', r.id, 'authenticated', 'authenticated', r.email,
        extensions.crypt(v_password, extensions.gen_salt('bf')), now(),
        '{"provider":"email","providers":["email"]}'::jsonb,
        jsonb_build_object('full_name', r.full_name), now(), now(), '', '', '', '');
      insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
      values (gen_random_uuid(), r.id, r.id::text,
        jsonb_build_object('sub', r.id::text, 'email', r.email, 'email_verified', true),
        'email', now(), now(), now());
    end if;
  end loop;
end $$;
select value as "Пароль тестовых аккаунтов (сохраните!)" from _esm_password;
