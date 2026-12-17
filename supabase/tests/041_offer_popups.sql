-- 0048: the offers popup. The public (guests included) reads only a live row,
-- an admin reads and writes all of them, nobody else writes, and the table's
-- checks refuse an empty or lopsided offer. Rolls back.
reset role;
begin;
do $wrap$
begin
  execute $fn$
    create or replace function auth.uid() returns uuid language sql stable as $body$
      select coalesce(
        nullif(current_setting('request.jwt.claim.sub', true), ''),
        nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
    $body$
  $fn$;
exception when insufficient_privilege then
  raise notice 'auth.uid replacement skipped (read-only auth schema)';
end $wrap$;
do $wrap$
begin
  execute 'grant usage on schema auth to authenticated';
  execute 'grant execute on function auth.uid() to authenticated';
exception when insufficient_privilege then
  raise notice 'auth schema grants skipped (managed Supabase)';
end $wrap$;
grant usage on schema public to authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('a7000000-0000-4000-8000-000000000001'),
  ('a7000000-0000-4000-8000-000000000002');
insert into users (id, auth_provider) values
  ('a7000000-0000-4000-8000-000000000001', 'google'),
  ('a7000000-0000-4000-8000-000000000002', 'google');
insert into user_roles (user_id, role, status) values
  ('a7000000-0000-4000-8000-000000000002', 'admin', 'approved');

insert into offer_popups (id, title, body, promo_code, starts_at, ends_at, is_active) values
  ('a7100000-0000-4000-8000-000000000001', '{"ar": "عرض", "en": "Live"}', '{"ar": "نص", "en": "Text"}',
   'LIVE10', now() - interval '1 day', now() + interval '1 day', true),
  ('a7100000-0000-4000-8000-000000000002', '{"ar": "عرض", "en": "Off"}', '{"ar": "نص", "en": "Text"}',
   null, now() - interval '1 day', now() + interval '1 day', false),
  ('a7100000-0000-4000-8000-000000000003', '{"ar": "عرض", "en": "Soon"}', '{"ar": "نص", "en": "Text"}',
   null, now() + interval '1 day', now() + interval '2 days', true),
  ('a7100000-0000-4000-8000-000000000004', '{"ar": "عرض", "en": "Over"}', '{"ar": "نص", "en": "Text"}',
   null, now() - interval '2 days', now() - interval '1 day', true);

-- the checks refuse a bad row before any policy matters
create function t_offer_bad(p_sql text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when check_violation then
  return true;
end $f$;

select t_assert(t_offer_bad($$insert into offer_popups (title, body, starts_at, ends_at)
  values ('{"ar": "x", "en": "x"}', '{"ar": "x", "en": "x"}', now(), now())$$),
  'an offer must end after it starts');
select t_assert(t_offer_bad($$insert into offer_popups (title, body, starts_at, ends_at)
  values ('{"ar": "x"}', '{"ar": "x", "en": "x"}', now(), now() + interval '1 day')$$),
  'the title needs both languages');
select t_assert(t_offer_bad($$insert into offer_popups (title, body, starts_at, ends_at)
  values ('{"ar": "x", "en": "x"}', '{"ar": "x", "en": "  "}', now(), now() + interval '1 day')$$),
  'a blank text is refused');
select t_assert(t_offer_bad($$insert into offer_popups (title, body, promo_code, starts_at, ends_at)
  values ('{"ar": "x", "en": "x"}', '{"ar": "x", "en": "x"}', 'no spaces', now(), now() + interval '1 day')$$),
  'a promo code with spaces is refused');

grant execute on function t_offer_bad(text) to authenticated;

-- a write that RLS refuses raises 42501 or changes no row
create function t_offer_write(p_sql text) returns int
language plpgsql as $f$
declare n int;
begin
  execute p_sql;
  get diagnostics n = row_count;
  return n;
exception when insufficient_privilege then
  return -1;
end $f$;
grant execute on function t_offer_write(text) to authenticated;

-- ANONYMOUS (a guest): only the live row
set role authenticated;
select set_config('request.jwt.claims', '', false);
-- Scoped to this file's own offers (ids a7100000-*): the public policy lets a
-- guest read every live row in the table, so an unscoped count also counts an
-- offer another run left behind, and the nightly went red on exactly that.
select t_assert((select count(*) from offer_popups where id::text like 'a7100000-%') = 1
  and (select title ->> 'en' from offer_popups where id::text like 'a7100000-%') = 'Live',
  'a guest reads only the live offer');
select t_assert(t_offer_write($$insert into offer_popups (title, body, starts_at, ends_at)
  values ('{"ar": "x", "en": "x"}', '{"ar": "x", "en": "x"}', now(), now() + interval '1 day')$$) = -1,
  'a guest cannot create an offer');

-- A CUSTOMER: same view, no writes
select set_config('request.jwt.claims', '{"sub":"a7000000-0000-4000-8000-000000000001"}', false);
select t_assert((select count(*) from offer_popups where id::text like 'a7100000-%') = 1,
  'a customer reads only the live offer');
select t_assert(t_offer_write($$insert into offer_popups (title, body, starts_at, ends_at)
  values ('{"ar": "x", "en": "x"}', '{"ar": "x", "en": "x"}', now(), now() + interval '1 day')$$) = -1,
  'a customer cannot create an offer');
select t_assert(t_offer_write($$update offer_popups set is_active = false
  where id = 'a7100000-0000-4000-8000-000000000001'$$) = 0,
  'a customer cannot switch an offer off');
select t_assert(t_offer_write($$delete from offer_popups
  where id = 'a7100000-0000-4000-8000-000000000001'$$) = 0,
  'a customer cannot delete an offer');

-- the ADMIN reads all four, creates, edits, switches off and deletes
select set_config('request.jwt.claims', '{"sub":"a7000000-0000-4000-8000-000000000002"}', false);
select t_assert((select count(*) from offer_popups where id::text like 'a7100000-%') = 4,
  'an admin reads every offer');
select t_assert(t_offer_write($$insert into offer_popups (id, title, body, promo_code, starts_at, ends_at)
  values ('a7100000-0000-4000-8000-000000000005', '{"ar": "x", "en": "New"}', '{"ar": "x", "en": "x"}',
          'NEW20', now(), now() + interval '1 day')$$) = 1,
  'an admin creates an offer');
select t_assert(t_offer_write($$update offer_popups set is_active = false
  where id = 'a7100000-0000-4000-8000-000000000001'$$) = 1,
  'an admin switches an offer off');
select t_assert(t_offer_write($$delete from offer_popups
  where id = 'a7100000-0000-4000-8000-000000000004'$$) = 1,
  'an admin deletes an offer');

-- switched off, the offer leaves the guest's view at once
select set_config('request.jwt.claims', '', false);
select t_assert((select count(*) from offer_popups where id::text like 'a7100000-%') = 1
  and (select title ->> 'en' from offer_popups where id::text like 'a7100000-%') = 'New',
  'after the switch-off a guest sees the newest remaining live offer');
reset role;

-- the edit stamped updated_at
select t_assert((select updated_at >= created_at from offer_popups
  where id = 'a7100000-0000-4000-8000-000000000001'), 'updated_at moves on edit');
rollback;
