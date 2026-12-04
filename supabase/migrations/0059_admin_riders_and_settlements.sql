-- 0059: admin riders, cash settlement, and the vendor payouts statement.
--
-- Riders (rules-v1: rider accounts exist only when Ali makes or approves them;
-- driver mode is off until he approves). A rider is a normal user with an
-- approved 'rider' role. The admin can:
--   admin_create_rider(email, vendor)  a person who has signed in once becomes a rider
--   admin_decide_rider(user, decision)  approve, reject or revoke a driver-mode request
--   admin_link_rider(user, vendor)  link a rider to one vendor, or null to unlink
--   admin_riders_list()  everyone with a rider role, request status, vendor, cash owed
--
-- Cash (cash only, integer piasters, all maths here, never in the browser).
-- A ledger balance is the sum of the account's entries: for a rider it is the
-- cash the rider still owes Ali; for a vendor it is the food money Ali still
-- owes the vendor. A settlement is the only thing that moves it back to zero:
-- a settlements row plus one negative 'settlement' ledger entry (append-only,
-- a correction is a new 'adjustment', never an edit).
--   admin_settlement_accounts(type)  every rider or vendor with its balance
--   admin_settle(type, account, amount, note)  record cash handed over or paid out
--   admin_ledger_statement(type, account, limit, before)  one account, newest first
--   vendor_payouts(vendor, limit, before)  the vendor's own payouts screen, or the admin's view of it
--
-- Errors are P0001 with the message 'admin_money:<code>':
--   not_signed_in, not_admin, not_your_vendor, invalid_type, invalid_amount,
--   exceeds_balance, no_account, user_not_found, invalid_decision,
--   not_a_rider, vendor_not_found, invalid_email

create or replace function money_fail(p_code text) returns void
language plpgsql as $$
begin
  raise exception 'admin_money:%', p_code using errcode = 'P0001';
end $$;

create or replace function money_require_admin() returns void
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then perform money_fail('not_signed_in'); end if;
  if not is_admin() then perform money_fail('not_admin'); end if;
end $$;

create or replace function money_account_exists(p_type text, p_account uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select case p_type
    when 'rider' then exists (select 1 from riders where user_id = p_account)
    when 'vendor' then exists (select 1 from vendors where id = p_account)
    else false end
$$;

create or replace function money_balance(p_type text, p_account uuid) returns bigint
language sql stable security definer set search_path = public as $$
  select coalesce(sum(amount), 0)::bigint from ledger_entries
   where account_type = p_type and account_id = p_account
$$;

-- riders ------------------------------------------------------------------

create or replace function admin_riders_list() returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform money_require_admin();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'user_id', ur.user_id,
      'name', u.display_name,
      'email', u.email,
      'phone', u.phone,
      'status', ur.status,
      'requested_at', ur.requested_at,
      'vendor_id', r.vendor_id,
      'vendor_name', v.name,
      'is_online', coalesce(r.is_online, false),
      'owes', case when r.user_id is null then 0 else money_balance('rider', ur.user_id) end
    ) order by (ur.status = 'requested') desc, ur.requested_at desc)
    from user_roles ur
    join users u on u.id = ur.user_id and u.deleted_at is null
    left join riders r on r.user_id = ur.user_id
    left join vendors v on v.id = r.vendor_id
    where ur.role = 'rider'), '[]'::jsonb);
end $$;

create or replace function money_make_rider(p_user uuid, p_vendor uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  insert into user_roles (user_id, role, status, decided_by, decided_at)
  values (p_user, 'rider', 'approved', auth.uid(), now())
  on conflict (user_id, role) do update
    set status = 'approved', decided_by = auth.uid(), decided_at = now();
  insert into riders (user_id) values (p_user) on conflict do nothing;
  if p_vendor is not null then
    perform admin_link_rider(p_user, p_vendor);
  end if;
end $$;

create or replace function admin_create_rider(p_email text, p_vendor uuid default null) returns uuid
language plpgsql security definer set search_path = public as $$
declare v_user uuid; v_email text := lower(btrim(coalesce(p_email, '')));
begin
  perform money_require_admin();
  if v_email = '' or position('@' in v_email) < 2 then perform money_fail('invalid_email'); end if;
  select id into v_user from users
   where lower(email) = v_email and deleted_at is null order by created_at limit 1;
  if v_user is null then perform money_fail('user_not_found'); end if;
  if p_vendor is not null and not exists (select 1 from vendors where id = p_vendor) then
    perform money_fail('vendor_not_found');
  end if;
  perform money_make_rider(v_user, p_vendor);
  return v_user;
end $$;

create or replace function admin_decide_rider(p_user uuid, p_decision text) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform money_require_admin();
  if p_decision not in ('approve', 'reject', 'revoke') then perform money_fail('invalid_decision'); end if;
  if not exists (select 1 from user_roles where user_id = p_user and role = 'rider') then
    perform money_fail('not_a_rider');
  end if;
  if p_decision = 'approve' then
    perform money_make_rider(p_user, null);
    return;
  end if;
  update user_roles
     set status = case p_decision when 'reject' then 'rejected' else 'revoked' end,
         decided_by = auth.uid(), decided_at = now()
   where user_id = p_user and role = 'rider';
  -- driver mode goes off at once: no shift, not online
  update riders set is_online = false, current_shift_id = null where user_id = p_user;
  update shifts set ended_at = now() where rider_id = p_user and ended_at is null;
end $$;

create or replace function admin_link_rider(p_user uuid, p_vendor uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  perform money_require_admin();
  if not exists (select 1 from riders where user_id = p_user) then perform money_fail('not_a_rider'); end if;
  if p_vendor is not null and not exists (select 1 from vendors where id = p_vendor) then
    perform money_fail('vendor_not_found');
  end if;
  -- a rider belongs to at most one vendor (rules-v1: a linked rider takes only that vendor's orders)
  delete from vendor_riders where rider_id = p_user and vendor_id is distinct from p_vendor;
  if p_vendor is not null then
    insert into vendor_riders (vendor_id, rider_id, linked_by) values (p_vendor, p_user, auth.uid())
    on conflict do nothing;
  end if;
  update riders set vendor_id = p_vendor where user_id = p_user;
end $$;

-- cash ----------------------------------------------------------------------

create or replace function admin_settlement_accounts(p_type text) returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform money_require_admin();
  if p_type = 'rider' then
    return coalesce((
      select jsonb_agg(jsonb_build_object(
        'account_id', r.user_id, 'name', jsonb_build_object('en', u.display_name, 'ar', u.display_name),
        'balance', coalesce(b.bal, 0), 'last_settled_at', s.at) order by coalesce(b.bal, 0) desc, u.display_name)
      from riders r
      join users u on u.id = r.user_id
      left join (select account_id, sum(amount) bal from ledger_entries
                  where account_type = 'rider' group by account_id) b on b.account_id = r.user_id
      left join (select account_id, max(settled_at) at from settlements
                  where account_type = 'rider' group by account_id) s on s.account_id = r.user_id
      where r.vendor_id is null), '[]'::jsonb);
  elsif p_type = 'vendor' then
    return coalesce((
      select jsonb_agg(jsonb_build_object(
        'account_id', v.id, 'name', v.name,
        'balance', coalesce(b.bal, 0), 'last_settled_at', s.at) order by coalesce(b.bal, 0) desc, v.slug)
      from vendors v
      left join (select account_id, sum(amount) bal from ledger_entries
                  where account_type = 'vendor' group by account_id) b on b.account_id = v.id
      left join (select account_id, max(settled_at) at from settlements
                  where account_type = 'vendor' group by account_id) s on s.account_id = v.id), '[]'::jsonb);
  end if;
  perform money_fail('invalid_type');
  return null;
end $$;

create or replace function admin_settle(p_type text, p_account uuid, p_amount bigint, p_note text default null)
returns uuid
language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_bal bigint;
begin
  perform money_require_admin();
  if p_type not in ('rider', 'vendor') then perform money_fail('invalid_type'); end if;
  if p_amount is null or p_amount <= 0 then perform money_fail('invalid_amount'); end if;
  if not money_account_exists(p_type, p_account) then perform money_fail('no_account'); end if;
  -- one settlement at a time per account, so two taps cannot both pass the balance check
  perform pg_advisory_xact_lock(hashtextextended(p_type || ':' || p_account::text, 0));
  v_bal := money_balance(p_type, p_account);
  if p_amount > v_bal then perform money_fail('exceeds_balance'); end if;
  insert into settlements (account_type, account_id, amount, settled_by, note)
  values (p_type, p_account, p_amount, auth.uid(), nullif(btrim(p_note), ''))
  returning id into v_id;
  insert into ledger_entries (account_type, account_id, entry_type, amount, settlement_id, note, created_by)
  values (p_type, p_account, 'settlement', -p_amount, v_id, nullif(btrim(p_note), ''), auth.uid());
  return v_id;
end $$;

-- one account's rows, newest first, keyed by the ledger id so a page never skips or repeats
create or replace function money_statement(p_type text, p_account uuid, p_limit int, p_before bigint)
returns jsonb
language sql stable security definer set search_path = public as $$
  select coalesce(jsonb_agg(row_to_json(x)::jsonb order by x.id desc), '[]'::jsonb) from (
    select e.id, e.entry_type, e.amount, e.note, e.created_at,
           case when e.order_id is null then null else order_code(e.order_id) end as order_code
      from ledger_entries e
     where e.account_type = p_type and e.account_id = p_account
       and (p_before is null or e.id < p_before)
     order by e.id desc
     limit least(greatest(coalesce(p_limit, 20), 1), 100)) x
$$;

create or replace function admin_ledger_statement(p_type text, p_account uuid, p_limit int default 20, p_before bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  perform money_require_admin();
  if p_type not in ('rider', 'vendor') then perform money_fail('invalid_type'); end if;
  return jsonb_build_object(
    'balance', money_balance(p_type, p_account),
    'rows', money_statement(p_type, p_account, p_limit, p_before));
end $$;

create or replace function vendor_payouts(p_vendor uuid, p_limit int default 20, p_before bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null then perform money_fail('not_signed_in'); end if;
  if not (is_admin() or is_vendor_member(p_vendor)) then perform money_fail('not_your_vendor'); end if;
  return jsonb_build_object(
    'food', (select coalesce(sum(amount), 0) from ledger_entries
              where account_type = 'vendor' and account_id = p_vendor and entry_type in ('vendor_food_due', 'refusal_food_due')),
    'adjustments', (select coalesce(sum(amount), 0) from ledger_entries
                     where account_type = 'vendor' and account_id = p_vendor and entry_type = 'adjustment'),
    'settled', (select coalesce(-sum(amount), 0) from ledger_entries
                 where account_type = 'vendor' and account_id = p_vendor and entry_type = 'settlement'),
    'balance', money_balance('vendor', p_vendor),
    'rows', money_statement('vendor', p_vendor, p_limit, p_before));
end $$;

-- clients call only the admin and vendor entry points; the helpers stay internal
do $$
declare f text;
begin
  foreach f in array array[
    'money_fail(text)', 'money_require_admin()', 'money_account_exists(text, uuid)',
    'money_balance(text, uuid)', 'money_make_rider(uuid, uuid)', 'money_statement(text, uuid, int, bigint)'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('revoke all on function %s from authenticated', f);
    end if;
    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('revoke all on function %s from anon', f);
    end if;
  end loop;
  foreach f in array array[
    'admin_riders_list()', 'admin_create_rider(text, uuid)', 'admin_decide_rider(uuid, text)',
    'admin_link_rider(uuid, uuid)', 'admin_settlement_accounts(text)', 'admin_settle(text, uuid, bigint, text)',
    'admin_ledger_statement(text, uuid, int, bigint)', 'vendor_payouts(uuid, int, bigint)'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('grant execute on function %s to authenticated', f);
    end if;
    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('revoke all on function %s from anon', f);
    end if;
  end loop;
end $$;
