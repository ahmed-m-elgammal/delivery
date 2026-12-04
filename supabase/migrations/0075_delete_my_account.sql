-- 0075: a customer deletes their own account.
--
-- schema-v1 section 1 and the profile wireframe: delete anonymizes personal
-- fields and keeps order rows for accounting. The users row stays (orders
-- reference it), but nothing in it identifies the person any more.
--
-- delete_my_account():
--   * refuses while an order still has a part that is not finished, so a
--     customer cannot vanish under a rider who is on the way;
--   * clears name, email, phone, and marks users.deleted_at;
--   * soft-deletes saved addresses and removes push tokens;
--   * leaves orders, ledger and events untouched (accounting).
-- The app then signs the person out. Removing the auth.users login itself is
-- an admin-API call, so it is not done here.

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
end;
$$;

revoke execute on function delete_my_account() from public;
grant execute on function delete_my_account() to authenticated;
