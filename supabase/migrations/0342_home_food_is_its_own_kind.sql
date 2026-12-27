-- 0342: home food (الاكل البيتي) is a store type of its own, and it can never be
-- on auto-confirm.
--
-- Ali's decision, 26 Dec 2026: each mom is a vendor under a new type, she marks
-- the food prepared, and a rider collects it. Everything else about a vendor is
-- already generic (0003), so the type is one row in vendor_types and the console
-- picks it up with no web change - the create form reads that table at run time.
--
-- The guard is the part that is code. 0315 gives a vendor vendors.auto_confirm,
-- and when it is on the automatic path accepts, sets preparing and marks the
-- part ready at placement. On a home kitchen that is a rider sent to collect
-- food nobody has cooked, so the flag is forced off for this type in the
-- database rather than left to an admin remembering not to tick it:
--
--   * the trigger clears the flag whenever the row is written, so a vendor
--     switched to home_kitchen from another type loses the flag in the same
--     statement instead of being refused;
--   * the check constraint states the invariant for any path that gets past the
--     trigger, and keeps it true even if the trigger is ever dropped.
--
-- 0341 is the vendor offers migration on another branch; this one takes 0342 so
-- the two can land in either order without a duplicate number. 0341's header
-- still says home_kitchen has no migration of its own - that was true when it
-- was written and is not any more; it is left alone because it is applied.

-- 6, not 5: 0341 puts store at 5 on a database that has never seen this row,
-- and two kinds on one number come back in whichever order Postgres likes.
insert into vendor_types (code, name, sort_order) values
  ('home_kitchen', '{"ar": "الأكل البيتي", "en": "Home Food"}', 6)
on conflict (code) do nothing;

create or replace function a_home_kitchen_is_never_on_auto_confirm()
returns trigger
language plpgsql as $$
begin
  if new.type_code = 'home_kitchen' and new.auto_confirm then
    new.auto_confirm := false;
  end if;
  return new;
end;
$$;
comment on function a_home_kitchen_is_never_on_auto_confirm() is
  'Clears vendors.auto_confirm for a home_kitchen row (0342): the automatic path would mark her order ready at placement, which sends a rider for food nobody cooked.';

drop trigger if exists vendors_home_kitchen_never_auto on vendors;
create trigger vendors_home_kitchen_never_auto
  before insert or update of type_code, auto_confirm on vendors
  for each row execute function a_home_kitchen_is_never_on_auto_confirm();

alter table vendors
  drop constraint if exists vendors_home_kitchen_is_never_auto;
alter table vendors
  add constraint vendors_home_kitchen_is_never_auto
  check (type_code <> 'home_kitchen' or auto_confirm = false);

revoke execute on function a_home_kitchen_is_never_on_auto_confirm() from public;
do $g$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function a_home_kitchen_is_never_on_auto_confirm() from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function a_home_kitchen_is_never_on_auto_confirm() from authenticated;
  end if;
end $g$;
