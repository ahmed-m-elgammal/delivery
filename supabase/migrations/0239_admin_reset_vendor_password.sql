-- 0239: an admin resets a shop owner's password, and the trail says who did it.
--
-- Why this file exists. The console makes a shop's login with the shop (0192,
-- create-vendor-login) and until today had no way to change its password. The
-- four original shops run on addresses on marketak.internal, a reserved domain
-- nobody can receive mail on, so the usual "forgot your password" mail cannot
-- reach them: a password lost is a shop locked out for good.
--
-- The password itself is set on the auth server by
-- supabase/functions/reset-vendor-password, because that needs the service_role
-- key and a browser must never hold one. This file is the other half of the
-- action: the audit row, written by an admin-only function the way 0209 wrote
-- the row for every other vendor action.
--
-- Why the record is a separate call, made after the password is set. audit_log
-- is append-only (0011), so a row written before the auth server answered would
-- claim a reset that may never have happened and could never be taken back. The
-- function records the change once it is made, and the edge function answers a
-- distinct failure when the record cannot be written - so the admin is told the
-- password changed and the trail did not, instead of being left with an
-- unaudited change he does not know about.
--
-- The login is checked, never trusted: p_user_id has to be the owner of
-- p_vendor_id in vendor_staff. A row can therefore never name a login that does
-- not run that shop, and the function cannot be used to write a trail for
-- somebody else's account.

create or replace function admin_record_vendor_password_reset(p_vendor_id uuid, p_user_id uuid)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_email text;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if p_vendor_id is null or p_user_id is null then
    raise exception 'vendor:not_found' using errcode = 'P0001';
  end if;
  if not exists (select 1 from vendors where id = p_vendor_id) then
    raise exception 'vendor:not_found' using errcode = 'P0001';
  end if;
  select u.email into v_email
    from vendor_staff s
    join users u on u.id = s.user_id
   where s.vendor_id = p_vendor_id
     and s.user_id = p_user_id
     and s.staff_role = 'owner';
  if not found then
    raise exception 'vendor:not_owner' using errcode = 'P0001';
  end if;
  -- The password is not here, and never will be: the row says a new password
  -- was set on this login, by this admin, at this time. Nothing else.
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_reset_vendor_password', 'vendors', p_vendor_id::text,
          jsonb_build_object('user_id', p_user_id, 'owner_email', v_email));
  return jsonb_build_object('vendor_id', p_vendor_id, 'user_id', p_user_id, 'email', v_email);
end $$;

revoke execute on function admin_record_vendor_password_reset(uuid, uuid) from public, anon;
grant execute on function admin_record_vendor_password_reset(uuid, uuid) to authenticated;

comment on function admin_record_vendor_password_reset(uuid, uuid) is
  'Records that an admin set a new password on a shop owner login (0239). Writes the audit_log row and nothing else; the password itself is stored nowhere in this database.';
