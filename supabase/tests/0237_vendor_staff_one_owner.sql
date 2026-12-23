-- A shop has one owner (0237), and the index that says so is the invariant under
-- the console's check: the second link fails at the insert, which is what lets
-- create-vendor-login roll its new login back instead of leaving a shop with two
-- owners. Staff rows are not touched by it.
begin;

insert into auth.users (id) values
  ('c4a70000-0000-4000-8000-000000000001'),
  ('c4a70000-0000-4000-8000-000000000002'),
  ('c4a70000-0000-4000-8000-000000000003');
insert into users (id, auth_provider, display_name) values
  ('c4a70000-0000-4000-8000-000000000001', 'email', 'Owner One'),
  ('c4a70000-0000-4000-8000-000000000002', 'email', 'Owner Two'),
  ('c4a70000-0000-4000-8000-000000000003', 'email', 'Shop Staff');
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('c4a73000-0000-4000-8000-000000000001', 'restaurant', 'one-owner-shop',
   '{"ar": "محل", "en": "One Owner Shop"}', 'draft', 'platform_riders');

-- the first owner is what the add-vendor flow links
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('c4a73000-0000-4000-8000-000000000001', 'c4a70000-0000-4000-8000-000000000001', 'owner');
select t_assert(
  (select count(*) from vendor_staff
    where vendor_id = 'c4a73000-0000-4000-8000-000000000001' and staff_role = 'owner') = 1,
  'the first owner is linked');

-- a second owner is refused by the database, not only by the screen
do $$
begin
  begin
    insert into vendor_staff (vendor_id, user_id, staff_role) values
      ('c4a73000-0000-4000-8000-000000000001', 'c4a70000-0000-4000-8000-000000000002', 'owner');
    raise exception 'TEST FAILED: a second owner was accepted';
  exception when unique_violation then
    null;
  end;
end $$;

-- and so is promoting an existing staff row to owner on a shop that has one
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('c4a73000-0000-4000-8000-000000000001', 'c4a70000-0000-4000-8000-000000000003', 'staff');
do $$
begin
  begin
    update vendor_staff set staff_role = 'owner'
     where vendor_id = 'c4a73000-0000-4000-8000-000000000001'
       and user_id = 'c4a70000-0000-4000-8000-000000000003';
    raise exception 'TEST FAILED: a staff row was promoted on top of the owner';
  exception when unique_violation then
    null;
  end;
end $$;

-- the owner row itself can still be written twice: the console's link is an
-- upsert, and a second link of the same person is not a second owner
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('c4a73000-0000-4000-8000-000000000001', 'c4a70000-0000-4000-8000-000000000001', 'owner')
  on conflict (vendor_id, user_id) do update set staff_role = excluded.staff_role;
select t_assert(
  (select count(*) from vendor_staff where vendor_id = 'c4a73000-0000-4000-8000-000000000001') = 2,
  'the shop holds its one owner and its one staff row');

-- staff rows are not limited: a second staff member on the same shop is fine
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('c4a73000-0000-4000-8000-000000000001', 'c4a70000-0000-4000-8000-000000000002', 'staff');
select t_assert(
  (select count(*) from vendor_staff
    where vendor_id = 'c4a73000-0000-4000-8000-000000000001' and staff_role = 'staff') = 2,
  'staff rows are not limited by the owner index');

rollback;
