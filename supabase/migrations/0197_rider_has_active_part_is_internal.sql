-- 0197: rider_has_active_part is internal, and says so to the API roles.
--
-- 0090 defined it as security definer and never revoked it, so it kept
-- Postgres's default: EXECUTE to PUBLIC. Supabase exposes every function in the
-- public schema at /rest/v1/rpc, so anon could call it with any rider's uuid and
-- learn whether that rider is carrying a live delivery. No client needs it -
-- its one caller is set_rider_online, which runs as the definer and passes its
-- own rider_uid() - so it gets the treatment every other helper in this schema
-- already has (0059's money helpers, 0187's rider_money_window).

revoke execute on function rider_has_active_part(uuid) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function rider_has_active_part(uuid) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function rider_has_active_part(uuid) from authenticated;
  end if;
end $grants$;
