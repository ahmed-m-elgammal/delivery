-- 0357: a home kitchen has no pin, and the RPC that answered one is closed.
--
-- 0343 closed the table, the vendor card and the shop page and missed the fifth
-- read. vendor_branch_pin(uuid) is security definer, granted to anon, and
-- answers the branch's exact lat/lon in two numbers - which is precisely the
-- thing Ali promised a customer never learns about her (26 Dec 2026: they see
-- her name, her photo and her food).
--
-- Two changes, because either one alone leaves a way in:
--   * the function answers null for a home kitchen, so a caller that is granted
--     it later still cannot read her place;
--   * the grants come off, so no customer and no guest can call it at all. No
--     app code calls it (grep: only supabase/tests/039), and the rider's door
--     comes from rider_card_json, which is his own and is not this function.
--
-- The body is 0046's, with the one rule added, so the branch it answers for is
-- still the oldest active one, the same branch place_order picks.

create or replace function vendor_branch_pin(p_vendor_id uuid)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_out jsonb;
begin
  -- her place is hers: no pin for a home kitchen, whatever the caller holds
  if vendor_hides_place(p_vendor_id) then
    return null;
  end if;
  execute $q$
    select jsonb_build_object(
             'lat', st_y(b.location::geometry),
             'lon', st_x(b.location::geometry))
      from vendor_branches b
     where b.vendor_id = $1 and b.is_active and b.location is not null
     order by b.created_at, b.id
     limit 1$q$
    into v_out using p_vendor_id;
  return v_out;
exception when undefined_function or undefined_object then
  -- no PostGIS in this database (st_x missing, or the geometry type):
  -- the address is still there, the pin is not
  return null;
end;
$$;
comment on function vendor_branch_pin(uuid) is
  'The branch pin for a pickup point (0046), null for a home kitchen (0357). No client grant: nothing in the app calls it.';

revoke execute on function vendor_branch_pin(uuid) from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function vendor_branch_pin(uuid) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function vendor_branch_pin(uuid) from authenticated;
  end if;
end $g$;
