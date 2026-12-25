-- 0338: a phone says which language it reads, so an announcement can reach it
-- in that language.
--
-- This runs before the pool push (0339) because that function reads
-- device_tokens.locale, and a sql-language body is checked when it is created.
--
-- Ali, 25 Dec 2026: custom notifications are written in Arabic and English and
-- each phone gets the language it reads. The server cannot guess that from the
-- order pushes, which carry keys and let the phone translate, so the phone now
-- says it once, when it registers its push token.
--
-- The value is a language code only ('ar' or 'en'), never a free string: it
-- chooses which stored sentence the announcement push carries, so anything
-- else falls back to Arabic, the app's first language. An older app that
-- registers without saying keeps working and is treated as Arabic.

alter table device_tokens add column if not exists locale text;

comment on column device_tokens.locale is
  'The language this phone reads, ar or en, sent when the token is registered. Chosen by the phone, never inferred. Null means Arabic.';

do $$
begin
  if not exists (
    select 1 from pg_constraint
     where conname = 'device_tokens_locale_check'
       and conrelid = 'device_tokens'::regclass) then
    alter table device_tokens
      add constraint device_tokens_locale_check
      check (locale is null or locale in ('ar', 'en'));
  end if;
end $$;

-- The two-argument form is replaced by a three-argument one with a default, so
-- a phone that has not updated still registers. Dropping first keeps one
-- function: two overloads would make a two-argument call ambiguous.
drop function if exists register_device_token(text, text);

create or replace function register_device_token(
  p_fcm_token text,
  p_platform text,
  p_locale text default null
) returns uuid
language plpgsql volatile security definer set search_path = public as $$
declare
  v_id uuid;
  v_locale text := case when p_locale in ('ar', 'en') then p_locale end;
begin
  if (select auth.uid()) is null then
    raise exception 'register_device_token: not signed in';
  end if;
  insert into device_tokens (user_id, fcm_token, platform, locale)
  values ((select auth.uid()), p_fcm_token, p_platform, v_locale)
  on conflict (fcm_token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        locale = coalesce(excluded.locale, device_tokens.locale),
        last_seen_at = now()
  returning id into v_id;
  return v_id;
end;
$$;

revoke execute on function register_device_token(text, text, text) from public;
do $$
begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function register_device_token(text, text, text) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function register_device_token(text, text, text) to authenticated;
  end if;
end $$;
