-- 0173: deleting an account wipes the saved address, not only its text.
--
-- What was wrong: 0097's delete_my_account cleared a saved address's line,
-- phone and label and soft-deleted the row, but the row kept its map point
-- (0002:40, not null) and the floor, apartment, landmark and note added later
-- (0156:38-41). A customer who deleted their account saw the address disappear
-- from the app while the exact door coordinates and the door details stayed in
-- the table.
--
-- Why null the columns instead of deleting the row: orders.address_id
-- references addresses (id) with no ON DELETE (0006:6), so every order the
-- customer placed from that address would refuse a delete, and rewriting that
-- reference would gain nothing. The order already carries its own copy of the
-- address and the door details (0006:7-9, 0156:52-55), and nothing reads a
-- saved address row by id once it is soft-deleted: place_order, quote_cart and
-- the app all filter deleted_at is null (0166:97, 0167:99, and the address
-- repository's own select).
--
-- So the row stays as a tombstone with nothing in it: the point becomes null,
-- which is why the column loses its not null here, and the four door details
-- go with it. Everything else delete_my_account does is unchanged: the profile
-- fields, the device tokens, the in-progress order block, the rider cash guard
-- and the soft delete itself.
--
-- Dropping the not null would also drop the only guard against a live address
-- with no point, and a client can write its own rows through PostgREST
-- (addresses_owner, 0017:80, recreated at 0023:60-61), while the fee engine
-- measures from that column. So the guard comes back as a constraint that says
-- what was meant: a live address needs a point, a tombstone does not. Both
-- halves of delete_my_account's UPDATE satisfy it, and so does an ordinary
-- soft delete that keeps the point.

alter table addresses alter column location drop not null;

alter table addresses
  add constraint addresses_point_when_live
  check (location is not null or deleted_at is not null);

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
