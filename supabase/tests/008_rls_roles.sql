-- Per-role RLS tests (task 0.10). Run last: this redefines the local
-- auth.uid() stub to read request.jwt.claims (the same setting the
-- managed Supabase built-in reads), and runs as the authenticated role.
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
  -- managed Supabase: schema auth is read-only; the built-in auth.uid
  -- reads request.jwt.claims, which the suite sets for each identity
  raise notice 'auth.uid replacement skipped (read-only auth schema)';
end $wrap$;

-- managed Supabase denies set role to roles the suite creates, so the
-- RLS tests run as the real authenticated role, which has both schema
-- auth privileges by default; these grants mirror its table access on
-- plain Postgres (the local runner grants the same)
grant usage on schema public to authenticated;
do $wrap$
begin
  execute 'grant usage on schema auth to authenticated';
  execute 'grant execute on function auth.uid() to authenticated';
exception when insufficient_privilege then
  raise notice 'auth schema grants skipped (managed Supabase)';
end $wrap$;
grant select on all tables in schema public to authenticated;
grant update on users to authenticated;

-- fixtures: a customer, a vendor with staff, a held (flagged) order, a
-- normal order, a linked rider, a suspended vendor, an admin
insert into auth.users (id) values
  ('61111111-1111-1111-1111-111111111111'),
  ('62222222-2222-2222-2222-222222222222'),
  ('63333333-3333-3333-3333-333333333333'),
  ('64444444-4444-4444-4444-444444444444');
insert into users (id, auth_provider) values
  ('61111111-1111-1111-1111-111111111111', 'google'),
  ('62222222-2222-2222-2222-222222222222', 'google'),
  ('63333333-3333-3333-3333-333333333333', 'google'),
  ('64444444-4444-4444-4444-444444444444', 'google');
update users set is_flagged = true where id = '61111111-1111-1111-1111-111111111111';
insert into user_roles (user_id, role, status) values
  ('64444444-4444-4444-4444-444444444444', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('6aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'restaurant', 'rls-resto', '{"en": "R"}', 'active'),
  ('6bbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', 'restaurant', 'rls-draft', '{"en": "D"}', 'draft');
insert into vendor_staff (vendor_id, user_id) values
  ('6aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '62222222-2222-2222-2222-222222222222');
insert into vendor_riders (vendor_id, rider_id) values
  ('6aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '63333333-3333-3333-3333-333333333333');
insert into orders (id, customer_id, needs_confirmation_call) values
  ('6c000000-0000-0000-0000-000000000001', '61111111-1111-1111-1111-111111111111', false),
  ('6c000000-0000-0000-0000-000000000002', '61111111-1111-1111-1111-111111111111', true);
insert into order_parts (id, order_id, vendor_id, flow_code) values
  ('6d000000-0000-0000-0000-000000000001', '6c000000-0000-0000-0000-000000000001', '6aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'delivery_platform'),
  ('6d000000-0000-0000-0000-000000000002', '6c000000-0000-0000-0000-000000000002', '6aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'delivery_platform');
insert into items (id, vendor_id, name) values
  ('6e000000-0000-0000-0000-000000000001', '6aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', '{"en": "Live"}'),
  ('6e000000-0000-0000-0000-000000000002', '6bbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb', '{"en": "Draft"}');
insert into promos (code, source, vendor_id, applies_to, discount_type, value, starts_at, expires_at, status, funded_by)
values ('HIDDEN10', 'vendor', '6aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa', 'products', 'percent', 10,
        now() - interval '1 day', now() + interval '1 day', 'active', 'vendor');

-- CUSTOMER
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"61111111-1111-1111-1111-111111111111"}', false);
select t_assert((select count(*) from users) = 1, 'customer reads only their own user row');
select t_assert((select count(*) from ledger_entries) = 0, 'customer reads no ledger');
select t_assert((select count(*) from promos) = 0, 'customer cannot enumerate promo codes');
select t_assert((select count(*) from settings where key = 'commission_pct') = 0,
  'commission setting is not customer-visible');
select t_assert((select count(*) from settings where key = 'cancel_window_min') = 1,
  'customer-facing settings are visible');
select t_assert((select count(*) from items) =
  (select count(*) from items i join vendors v on v.id = i.vendor_id where v.status = 'active'),
  'customer sees only active-vendor items');
select t_assert((select count(*) from vendors where status = 'draft') = 0,
  'customer cannot see draft vendors');
do $$
begin
  begin
    update users set is_flagged = false where id = '61111111-1111-1111-1111-111111111111';
    raise exception 'TEST FAILED: customer cleared is_flagged';
  exception when raise_exception then
    if sqlerrm not like 'account-control fields%' then raise; end if;
  end;
end $$;
-- customer still edits their own profile fields
update users set display_name = 'New Name' where id = '61111111-1111-1111-1111-111111111111';
select t_assert((select display_name from users where id = '61111111-1111-1111-1111-111111111111') = 'New Name',
  'customer edits own profile');
-- engine functions are server-only (review item 14): clients cannot call
-- price_promo directly; a quoting RPC will preview codes instead
do $$
begin
  begin
    perform price_promo('HIDDEN10', '61111111-1111-1111-1111-111111111111',
      '[{"vendor_id": "6aaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", "line_total": 1000}]', 2500);
  exception when insufficient_privilege then
    return;
  end;
  raise exception 'TEST FAILED: client called price_promo';
end $$;
reset role;

-- VENDOR STAFF: held (flagged) order hidden, normal order visible, own linked riders visible
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"62222222-2222-2222-2222-222222222222"}', false);
select t_assert((select count(*) from order_parts where id = '6d000000-0000-0000-0000-000000000001') = 1,
  'vendor sees the normal order part');
select t_assert((select count(*) from order_parts where id = '6d000000-0000-0000-0000-000000000002') = 0,
  'Q27: vendor does not see a held flagged order');
select t_assert((select count(*) from vendor_riders) = 1,
  'vendor sees own linked riders (Q18)');
reset role;

-- ADMIN sees the held order and the promo table
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"64444444-4444-4444-4444-444444444444"}', false);
select t_assert((select count(*) from order_parts where id = '6d000000-0000-0000-0000-000000000002') = 1,
  'admin sees the held order');
select t_assert((select count(*) from promos) >= 1, 'admin reads promos');
reset role;
