-- 0077: link a vendor owner by email (docs/production-go-live.md step 8).
--
-- admin_assign_vendor_staff_by_phone (0055) matches on users.phone, and no
-- dashboard screen sets a phone: a login created in the Supabase Auth dashboard
-- has an email and nothing else, so the owner route refused with
-- vendor:user_not_found and the admin had to write SQL by hand to get a vendor
-- live. The auth trigger already copies the address onto the users row (0039),
-- so the email is there from the first sign-in.
--
-- Same shape as the phone route: admin only here, then admin_assign_vendor_staff
-- does the work, so the vendor_staff rules stay in one place. The address is
-- compared case-insensitively and trimmed, and an address that matches more
-- than one row takes the oldest, which is the login the person actually uses.

create or replace function admin_assign_vendor_staff_by_email(
  p_vendor_id uuid, p_email text, p_staff_role text default 'owner')
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_user uuid;
  v_email text := lower(btrim(coalesce(p_email, '')));
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if v_email = '' then
    raise exception 'vendor:user_not_found' using errcode = 'P0001';
  end if;
  select id into v_user
    from users
   where lower(btrim(email)) = v_email
   order by created_at
   limit 1;
  if v_user is null then
    raise exception 'vendor:user_not_found' using errcode = 'P0001';
  end if;
  perform admin_assign_vendor_staff(p_vendor_id, v_user, p_staff_role);
end $$;

revoke execute on function admin_assign_vendor_staff_by_email(uuid, text, text) from public, anon;
grant execute on function admin_assign_vendor_staff_by_email(uuid, text, text) to authenticated;
