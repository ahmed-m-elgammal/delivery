-- 0090: a rider's own online flag, and their own money statement.
--
-- The rider app needs two things the schema already stores but never exposed to
-- the rider: whether they are online (riders.is_online, 0007) and their own
-- ledger (0008, 0059). Both are reads and writes on the rider's own row, so
-- both key on the rider's user id and never on riders.vendor_id: vendor_id is
-- nullable on purpose (0007:4) and null is the platform rider, which is what
-- dispatch already selects on (0053: `r.vendor_id is null and r.is_online`).
-- Reaching for vendor_id here would leave a platform rider with no earnings.
--
-- set_rider_online(p_online)
--   * writes the caller's own flag only; there is no argument naming a rider;
--   * refused while any of the caller's parts is not finished, so a rider
--     cannot go offline in the middle of a delivery and drop off the board;
--   * refused for an account without an approved rider role.
--
-- rider_statement(p_limit, p_before)
--   * the caller's own ledger rows, newest first, keyed on the entry id so a
--     page never skips or repeats (the shape 0059's money_statement uses);
--   * with the four figures the app shows: the balance (cash still owed),
--     earned (delivery earnings, which 0015 writes as negative rider_earning
--     rows), collected (cash taken from customers) and handed_in (settlements,
--     which 0059 writes as negative settlement rows);
--   * money_balance and money_statement stay admin-only (0059 revokes them
--     from authenticated); this is the rider's own read of their own rows, in
--     one security-definer call so the sums are written down once.
--
-- request_my_account_deletion()
--   * the rider's deletion is a request, not a wipe. delete_my_account (0075)
--     nulls the profile and signs the person out on the spot, and it only
--     looks at an unfinished order as the customer, so a rider using it would
--     lose their account mid-delivery with cash in hand;
--   * this sets users.deletion_requested_at and nothing else, refused while the
--     rider has a part in flight or a balance that is not zero, so ops decide
--     when the wipe happens and nothing is half-settled when it does;
--   * admin_clear_account_deletion is the ops side. One timestamp, no table.
--
-- Errors are P0001 with 'rider:<code>': not_signed_in, not_a_rider,
-- active_part, cash_unsettled, no_rider_row.

-- The caller, checked once. Internal: no client grant.
create or replace function rider_uid() returns uuid
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'rider:not_signed_in';
  end if;
  if not exists (
    select 1 from user_roles
     where user_id = v_uid and role = 'rider' and status = 'approved'
  ) then
    raise exception using errcode = 'P0001', message = 'rider:not_a_rider';
  end if;
  return v_uid;
end $$;

-- True while the rider has a part that is not finished.
create or replace function rider_has_active_part(p_rider uuid) returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1
      from order_parts p
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where p.rider_id = p_rider and not ss.is_terminal
  )
$$;

create or replace function set_rider_online(p_online boolean) returns boolean
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := rider_uid();
begin
  if not p_online and rider_has_active_part(v_uid) then
    raise exception using errcode = 'P0001', message = 'rider:active_part';
  end if;
  update riders set is_online = p_online where user_id = v_uid;
  if not found then
    raise exception using errcode = 'P0001', message = 'rider:no_rider_row';
  end if;
  return p_online;
end $$;

create or replace function rider_statement(p_limit int default 20, p_before bigint default null)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := rider_uid();
begin
  return jsonb_build_object(
    'is_online', (select coalesce(r.is_online, false) from riders r where r.user_id = v_uid),
    'balance', coalesce((
      select sum(amount) from ledger_entries
       where account_type = 'rider' and account_id = v_uid), 0),
    'earned', coalesce((
      select -sum(amount) from ledger_entries
       where account_type = 'rider' and account_id = v_uid
         and entry_type = 'rider_earning'), 0),
    'collected', coalesce((
      select sum(amount) from ledger_entries
       where account_type = 'rider' and account_id = v_uid
         and entry_type = 'cash_collected'), 0),
    'handed_in', coalesce((
      select -sum(amount) from ledger_entries
       where account_type = 'rider' and account_id = v_uid
         and entry_type = 'settlement'), 0),
    'rows', (
      select coalesce(jsonb_agg(row_to_json(x)::jsonb order by x.id desc), '[]'::jsonb)
        from (
          select e.id, e.entry_type, e.amount, e.note, e.created_at,
                 case when e.order_id is null then null
                      else order_code(e.order_id) end as order_code
            from ledger_entries e
           where e.account_type = 'rider' and e.account_id = v_uid
             and (p_before is null or e.id < p_before)
           order by e.id desc
           limit least(greatest(coalesce(p_limit, 20), 1), 100)) x));
end $$;

alter table users add column if not exists deletion_requested_at timestamptz;

create or replace function request_my_account_deletion() returns timestamptz
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := rider_uid();
  v_balance bigint;
  v_at timestamptz;
begin
  select coalesce(sum(amount), 0) into v_balance
    from ledger_entries
   where account_type = 'rider' and account_id = v_uid;
  if v_balance <> 0 then
    raise exception using errcode = 'P0001', message = 'rider:cash_unsettled';
  end if;
  if rider_has_active_part(v_uid) then
    raise exception using errcode = 'P0001', message = 'rider:active_part';
  end if;
  update users set deletion_requested_at = coalesce(deletion_requested_at, now())
   where id = v_uid
  returning deletion_requested_at into v_at;
  if v_at is null then
    raise exception using errcode = 'P0001', message = 'rider:no_rider_row';
  end if;
  return v_at;
end $$;

create or replace function admin_clear_account_deletion(p_user uuid) returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null then
    raise exception using errcode = 'P0001', message = 'rider:not_signed_in';
  end if;
  if not is_admin() then
    raise exception using errcode = 'P0001', message = 'rider:not_admin';
  end if;
  update users set deletion_requested_at = null where id = p_user;
end $$;

-- clients call the entry points; the helpers stay internal
do $$
declare f text;
begin
  foreach f in array array['rider_uid()', 'rider_has_active_part(uuid)'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('revoke all on function %s from authenticated', f);
    end if;
    if exists (select 1 from pg_roles where rolname = 'anon') then
      execute format('revoke all on function %s from anon', f);
    end if;
  end loop;
  foreach f in array array[
    'set_rider_online(boolean)', 'rider_statement(int, bigint)',
    'request_my_account_deletion()', 'admin_clear_account_deletion(uuid)'] loop
    execute format('revoke all on function %s from public', f);
    if exists (select 1 from pg_roles where rolname = 'authenticated') then
      execute format('grant execute on function %s to authenticated', f);
    end if;
  end loop;
end $$;
