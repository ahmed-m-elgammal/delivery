-- 0318: a rider cannot delete his account while a held bag still carries his id.
--
-- 0314 stopped a held part counting as an unfinished delivery, which is what let
-- a rider go offline and end his shift with one on his name. delete_my_account
-- (0091, 0173, 0174) asks the same function for the same reason - it refuses
-- while a delivery is in flight so an account is not anonymised mid-order - and
-- the loosening reached it: a rider holding a held bag could delete, and the bag
-- would stay attached to a user with no name, no phone and no device token. The
-- release path would not even detach it, because that looks at riders.is_online
-- and delete_my_account never clears it.
--
-- So the deletion door gets its own condition: a part that carries his id and is
-- held is a reason to refuse, whatever rider_has_active_part says. Refused, not
-- cleared: a rider who has a live bag on his name should not be able to walk away
-- from it, and the refusal is the same rider:active_part sentence the app already
-- shows for a delivery in flight.
--
-- This is a new file rather than a line in 0091, 0173 and 0174 because those are
-- applied: changing a body there would reach a fresh database and nothing else,
-- and the test project would keep the old function. The definition below is
-- 0174's, which is the last one in the tree, with the one condition added.
--
-- Everything else is unchanged: the same first-attempt refusals, the same repeat
-- path for an already-anonymous profile, the same wipe.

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
    -- 0314 made a held part stop counting as an active delivery, which is right
    -- for going offline and wrong here: a held bag still carries the rider's id,
    -- and deleting the account would anonymise the person a live bag is attached
    -- to. The guard this file needs is the bag, not the work.
    if rider_has_active_part(v_uid)
       or exists (select 1 from order_parts p
                   where p.rider_id = v_uid and p.is_held) then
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
