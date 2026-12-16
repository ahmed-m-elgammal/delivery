-- 0209: the last two admin writes that left no audit row.
--
-- The sweep behind 0199 and 0208 found six admin functions that write and never
-- insert into audit_log. 0208 took the four that carry the most weight; these are
-- the other two: linking a rider to a vendor (which decides whose orders that
-- rider is offered) and clearing an account deletion request (which decides
-- whether an account survives).
--
-- NUMBER IS PROVISIONAL. Migration numbers are allocated centrally right now,
-- because several open branches each took the next free one and cannot see each
-- other. This file must be renumbered before it merges; the number in its name
-- means nothing until someone allocates it against every open branch.
--
-- Both follow the shape 0208 set: the row names the admin, and carries only what
-- changed. A call that changes nothing writes nothing - clearing a deletion
-- request that was never made is not an event.

create or replace function admin_link_rider(p_user uuid, p_vendor uuid) returns void
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
begin
  perform money_require_admin();
  if not exists (select 1 from riders where user_id = p_user) then perform money_fail('not_a_rider'); end if;
  if p_vendor is not null and not exists (select 1 from vendors where id = p_vendor) then
    perform money_fail('vendor_not_found');
  end if;
  -- a rider belongs to at most one vendor (rules-v1: a linked rider takes only that vendor's orders)
  delete from vendor_riders where rider_id = p_user and vendor_id is distinct from p_vendor;
  if p_vendor is not null then
    insert into vendor_riders (vendor_id, rider_id, linked_by) values (p_vendor, p_user, v_uid)
    on conflict do nothing;
  end if;
  update riders set vendor_id = p_vendor where user_id = p_user;
  -- a null vendor is the unlink, and it is the change worth recording just as
  -- much as the link: it decides whose orders the rider stops being offered
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_link_rider', 'riders', p_user::text,
          jsonb_build_object('rider_id', p_user, 'vendor_id', p_vendor));
end $$;

create or replace function admin_clear_account_deletion(p_user uuid) returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
  v_old timestamptz;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'rider:not_signed_in';
  end if;
  if not is_admin() then
    raise exception using errcode = 'P0001', message = 'rider:not_admin';
  end if;
  select deletion_requested_at into v_old from users where id = p_user;
  -- nothing requested, nothing cleared, nothing to record
  if v_old is null then
    return;
  end if;
  update users set deletion_requested_at = null where id = p_user;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_clear_account_deletion', 'users', p_user::text,
          jsonb_build_object('requested_at', v_old));
end $$;

comment on function admin_link_rider(uuid, uuid) is
  'Link a rider to a vendor, or unlink with a null vendor. Writes an audit_log row: the link decides whose orders the rider is offered (0209, provisional number).';

comment on function admin_clear_account_deletion(uuid) is
  'Clear an account deletion request. Writes an audit_log row when there was one to clear, and nothing when there was not (0209, provisional number).';
