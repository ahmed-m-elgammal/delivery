-- 0097: cash in a rider's pocket is not the same sum as his balance.
--
-- Two doors into a deletion ask whether a rider still owes cash, and both asked
-- money_balance, which sums every entry type on the account. The sum that
-- answers the question is narrower: the three entry types that move cash in a
-- rider's hand.
--
--   cash_collected   the customer's cash the rider took at the door, +amount
--   rider_earning    his own cut of it, -amount; it is his to keep, so it
--                    cancels the cash he is allowed to keep rather than adding
--                    a debt
--   settlement       the cash he handed in, -amount (0059:196-197)
--
-- Nothing else touches a rider's cash. platform_fee and promo_cost are written
-- on the platform account, vendor_food_due on the vendor account, refusal_fee
-- and refusal_food_due on the customer account (0015, 0020, 0024, 0028), and
-- adjustment has no writer at all. So the three above are the whole set, and
-- 0059's admin_settle is the only function that writes a settlement row: it is
-- the one path where a rider hands cash over.
--
-- What the wider sum got wrong, in both directions:
--
--   a rider with a debt on another entry type is refused although he holds no
--   cash at all, and cannot clear it from the rider app;
--   a rider carrying real cash is waved through when a credit of another type
--   happens to cancel it in the total.
--
-- This is not a comparison flip. The quantity under the comparison changes.
--
-- 0090 and 0091 carry the same test on two doors into a deletion, and 0091's
-- header says both doors must answer the same, so they move together. The
-- settlement cap in admin_settle is untouched: a rider hands in what he owes,
-- which is the same quantity, and 053 pins that behaviour.
--
-- Why a new number and not an edit to 0090 or 0091: marketak-test records a
-- sha256 of every file it applies and refuses to re-apply a recorded one
-- (tools/apply_migrations_supabase.sh, drift guard), so an edited file is drift
-- and blocks every apply behind it.

create or replace function rider_cash_held(p_rider uuid) returns bigint
language sql stable security definer set search_path = public as $$
  -- the three entry types that move cash in a rider's hand, and nothing else
  select coalesce(sum(amount), 0)::bigint
    from ledger_entries
   where account_type = 'rider' and account_id = p_rider
     and entry_type in ('cash_collected', 'rider_earning', 'settlement')
$$;

-- internal: the two deletion doors call it, a client does not
revoke all on function rider_cash_held(uuid) from public;
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    execute 'revoke all on function rider_cash_held(uuid) from authenticated';
  end if;
  if exists (select 1 from pg_roles where rolname = 'anon') then
    execute 'revoke all on function rider_cash_held(uuid) from anon';
  end if;
end $$;

comment on function admin_settle(text, uuid, bigint, text) is
  'The one path where cash is handed over: the only writer of a settlements row and of a settlement ledger entry (0059:193-197). Any rule about cash in a rider''s hand reads that entry, so a second writer here would need the guards in 0097 revisited.';

create or replace function request_my_account_deletion() returns timestamptz
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := rider_uid();
  v_at timestamptz;
begin
  if rider_cash_held(v_uid) > 0 then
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

create or replace function delete_my_account() returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'delete_my_account:not_signed_in';
  end if;
  if not exists (select 1 from users where id = v_uid and deleted_at is null) then
    raise exception using errcode = 'P0001', message = 'delete_my_account:profile_missing';
  end if;

  -- a rider holding cash is refused: the ledger would keep pointing at a person
  -- with no name left to reconcile against. The same quantity and the same code
  -- as the rider door, so a client cannot pick a door that lets him through.
  if rider_cash_held(v_uid) > 0 then
    raise exception using errcode = 'P0001', message = 'rider:cash_unsettled';
  end if;
  if rider_has_active_part(v_uid) then
    raise exception using errcode = 'P0001', message = 'rider:active_part';
  end if;

  if exists (
    select 1
      from orders o
      join order_parts p on p.order_id = o.id
      join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
     where o.customer_id = v_uid and not ss.is_terminal
  ) then
    raise exception using errcode = 'P0001', message = 'delete_my_account:active_order';
  end if;

  perform set_config('marketak.profile_writer', 'on', true);

  update users
     set display_name = null,
         email = null,
         phone = null,
         profile_complete = false,
         deleted_at = now()
   where id = v_uid;

  update addresses
     set line = null, phone = null, label = null, is_default = false,
         deleted_at = coalesce(deleted_at, now())
   where user_id = v_uid;

  delete from device_tokens where user_id = v_uid;
end $$;
