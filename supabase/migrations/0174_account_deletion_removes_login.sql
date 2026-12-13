-- 0174: deleting an account deletes the login, and the profile row outlives it.
--
-- The blocker this closes: 0075, 0091 and 0173 anonymize the profile, clear the
-- saved address and drop the push tokens, but the auth.users row survives. The
-- customer can sign in again with the same Google or Apple identity and lands
-- back on their own anonymized row, so what happened was deactivation, not
-- deletion. Apple's 5.1.1(v) refuses that on its own.
--
-- Removing a login is an admin API call, so it cannot happen in SQL: the edge
-- function delete-account makes it, with the service role, after this function
-- has finished. What this migration changes is what that function needs.
--
-- 1. users.id loses its foreign key to auth.users (0002:3). It was
--    "references auth.users (id) on delete cascade", so deleting the auth row
--    would cascade into public.users and then meet orders.customer_id
--    (0006:4, references users (id), no action): the delete would be refused
--    with a foreign key error for every customer who has ever ordered, which is
--    exactly the customer whose records the business has to keep. Without the
--    key the users row stays as a tombstone that the orders, the ledger and the
--    order history keep pointing at, and nothing in it names the person any
--    more. The identity that could sign in is gone from auth.users, and it is
--    the only place a login lives.
--
--    A new sign-up is not the old account: the provider hands back a new auth
--    user, the sign-in trigger (0039) inserts a users row for that new id, and
--    nothing reads or reuses the tombstone. users has no unique index on phone
--    or email (0002:2-16), so the same number can open the new row.
--
-- 2. delete_my_account() becomes repeatable. The function anonymizes first and
--    deletes the login second, so a login delete that fails (a lost answer, the
--    auth service briefly unavailable) leaves a profile that is already
--    anonymous. A second call used to answer 'profile_missing' and the account
--    could never be finished from the app; now a row already marked deleted
--    skips the refusals, repeats the sweep (every statement in it is
--    idempotent) and succeeds, so the retry reaches the login delete. For a
--    first attempt the refusals are unchanged: an order still moving, a rider's
--    cash, a rider's part in flight.
--
-- Nothing else moves. The profile fields, the saved address (0173), the push
-- tokens, the order rows and the ledger behave exactly as before.

do $fk$
declare
  v_name text;
begin
  select c.conname into v_name
    from pg_constraint c
   where c.conrelid = 'users'::regclass
     and c.confrelid = 'auth.users'::regclass
     and c.contype = 'f';
  if v_name is not null then
    execute format('alter table users drop constraint %I', v_name);
  end if;
end $fk$;

create or replace function delete_my_account() returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_deleted timestamptz;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'delete_my_account:not_signed_in';
  end if;

  select deleted_at into v_deleted from users where id = v_uid;
  if not found then
    raise exception using errcode = 'P0001', message = 'delete_my_account:profile_missing';
  end if;

  -- A first attempt runs the refusals. A repeat means the profile is already
  -- anonymous and only the login delete is left; there is nothing left to
  -- refuse, and refusing here would strand the account half-deleted.
  if v_deleted is null then
    -- a rider holding cash is refused: the ledger would keep pointing at a
    -- person with no name left to reconcile against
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
  end if;

  perform set_config('marketak.profile_writer', 'on', true);

  update users
     set display_name = null,
         email = null,
         phone = null,
         profile_complete = false,
         deleted_at = coalesce(deleted_at, now())
   where id = v_uid;

  -- the saved address keeps nothing that says where the customer lives: no
  -- text, no phone, no point, and none of the four door details
  update addresses
     set line = null,
         phone = null,
         label = null,
         location = null,
         floor = null,
         apartment = null,
         landmark = null,
         note = null,
         is_default = false,
         deleted_at = coalesce(deleted_at, now())
   where user_id = v_uid;

  delete from device_tokens where user_id = v_uid;
end $$;

revoke execute on function delete_my_account() from public;
grant execute on function delete_my_account() to authenticated;
