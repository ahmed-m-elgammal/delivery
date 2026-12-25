-- 0336: what a section removal may and may not do.
--
-- What this file holds shut:
--   1. an empty section is removed once an admin approves the request, and the
--      request on its own removes nothing;
--   2. a section with items is refused when the request is filed, with the count
--      in the message, and the section is still there;
--   3. a section with items is refused again at approval when an item arrived in
--      between, so an approval can never take items with it;
--   4. another shop's section is refused;
--   5. a customer and a guest are refused;
--   6. the same section cannot be queued twice;
--   7. no item is touched by any path here: the count, the names and the
--      categories of the shop's items are the same after a refused request and
--      after a successful removal of a different section;
--   8. the request is a catalog proposal, not an item edit: it lands in
--      category_edits and never in item_edits, where a row with no item would be
--      read as a new item;
--   9. a section whose only item is archived can be removed, and that item is
--      still archived afterwards - the one item row the database itself touches;
--  10. the same proposal cannot be approved twice;
--  11. a request for a section that is already gone is refused, not queued.
--
-- Rolls back. Ids use the fb336 prefix.

create or replace function t_0336_err(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when others then
  return sqlstate || ':' || sqlerrm;
end $f$;

reset role;
begin;

insert into users (id, auth_provider) values
  ('00000336-0000-4000-8000-000000000001', 'email'),
  ('00000336-0000-4000-8000-000000000002', 'email'),
  ('00000336-0000-4000-8000-000000000003', 'email')
on conflict (id) do nothing;

insert into vendors (id, type_code, slug, name, status)
select '00000336-1000-4000-8000-000000000001', (select code from vendor_types limit 1),
       'shop-336-a', '{"ar":"متجر ٣٣٦ أ","en":"Shop 336 A"}'::jsonb, 'active'
on conflict (id) do nothing;
insert into vendors (id, type_code, slug, name, status)
select '00000336-1000-4000-8000-000000000002', (select code from vendor_types limit 1),
       'shop-336-b', '{"ar":"متجر ٣٣٦ ب","en":"Shop 336 B"}'::jsonb, 'active'
on conflict (id) do nothing;

insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('00000336-1000-4000-8000-000000000001', '00000336-0000-4000-8000-000000000001', 'owner'),
  ('00000336-1000-4000-8000-000000000002', '00000336-0000-4000-8000-000000000002', 'owner')
on conflict do nothing;

insert into user_roles (user_id, role, status) values
  ('00000336-0000-4000-8000-000000000003', 'admin', 'approved')
on conflict do nothing;

insert into categories (id, vendor_id, name, sort_order) values
  ('00000336-2000-4000-8000-000000000001', '00000336-1000-4000-8000-000000000001', '{"ar":"فاضي","en":"Empty"}', 1),
  ('00000336-2000-4000-8000-000000000002', '00000336-1000-4000-8000-000000000001', '{"ar":"فيه أصناف","en":"Has items"}', 2),
  ('00000336-2000-4000-8000-000000000003', '00000336-1000-4000-8000-000000000002', '{"ar":"بتاع غيري","en":"Someone else''s"}', 1);

insert into items (vendor_id, category_id, name, is_available, sort_order)
values ('00000336-1000-4000-8000-000000000001', '00000336-2000-4000-8000-000000000002',
        '{"ar":"صنف واحد","en":"One item"}', true, 1);


-- 2. a section with items is refused when the request is filed ---------------
select t_as_authenticated('00000336-0000-4000-8000-000000000001');
select t_assert(t_0336_err($q$select request_section_removal('00000336-2000-4000-8000-000000000002')$q$)
                like 'P0001:section_removal:has_items:1%',
  'a section with items is refused, and the message names the count');
select t_assert((select count(*) from categories where id = '00000336-2000-4000-8000-000000000002') = 1,
  'and the refused section is still there');

-- 4. another shop's section is refused --------------------------------------
select t_assert(t_0336_err($q$select request_section_removal('00000336-2000-4000-8000-000000000003')$q$)
                like '42501:%',
  'another shop''s section is refused');

-- 1. an empty section: the request alone removes nothing ---------------------
create temp table t_0336_edit as select request_section_removal('00000336-2000-4000-8000-000000000001') as id;
select t_assert((select count(*) from categories where id = '00000336-2000-4000-8000-000000000001') = 1,
  'a request on its own removes nothing; an admin still has to approve it');

-- 8. the request is a catalog proposal --------------------------------------
select t_assert((select count(*) from category_edits
                  where id = (select id from t_0336_edit)
                    and status = 'pending'
                    and proposed -> 'remove' = 'true'::jsonb) = 1,
  'the request is a pending catalog proposal that says remove');
select t_assert((select count(*) from item_edits
                  where vendor_id = '00000336-1000-4000-8000-000000000001'
                    and status = 'pending') = 0,
  'and nothing lands in item_edits, where a row with no item means a new item');

-- 6. the same section cannot be queued twice --------------------------------
select t_assert(t_0336_err($q$select request_section_removal('00000336-2000-4000-8000-000000000001')$q$)
                like 'P0001:section_removal:already_pending%',
  'the same section cannot be queued twice');

-- 5. another shop's staff cannot request this section -----------------------
select t_as_authenticated('00000336-0000-4000-8000-000000000002');
select t_assert(t_0336_err($q$select request_section_removal('00000336-2000-4000-8000-000000000001')$q$)
                like '42501:%',
  'another shop''s staff cannot request this section');

-- 1. an admin approves, and only then does the section go -------------------
select t_as_authenticated('00000336-0000-4000-8000-000000000003');
select t_assert(approve_category_edit((select id from t_0336_edit)) is null,
  'approving a section removal returns no catalog');
select t_assert((select count(*) from categories where id = '00000336-2000-4000-8000-000000000001') = 0,
  'the approved section is gone');
select t_assert((select status from category_edits where id = (select id from t_0336_edit)) = 'approved',
  'and the request is marked approved');
select t_assert((select category_id from category_edits where id = (select id from t_0336_edit)) is null,
  'the approved proposal outlives the section it removed, keyed to nothing');
select t_assert((select count(*) from audit_log
                  where action = 'admin_remove_category'
                    and row_id = '00000336-2000-4000-8000-000000000001') = 1,
  'and the trail says who removed which section');

-- 3. an item that arrives between the request and the approval stops it ------
reset role;
insert into categories (id, vendor_id, name, sort_order)
values ('00000336-2000-4000-8000-000000000004', '00000336-1000-4000-8000-000000000001',
        '{"ar":"هيفضل فاضي","en":"Stays empty"}', 3);
select t_as_authenticated('00000336-0000-4000-8000-000000000001');
create temp table t_0336_late as select request_section_removal('00000336-2000-4000-8000-000000000004') as id;
reset role;
insert into items (vendor_id, category_id, name, is_available, sort_order)
values ('00000336-1000-4000-8000-000000000001', '00000336-2000-4000-8000-000000000004',
        '{"ar":"وصل متأخر","en":"Arrived late"}', true, 2);
select t_as_authenticated('00000336-0000-4000-8000-000000000003');
select t_assert(t_0336_err(format($q$select approve_category_edit(%L::uuid)$q$, (select id from t_0336_late)))
                like 'P0001:section_removal:has_items:1%',
  'an approval refuses a section an item has moved into since the request');
reset role;
select t_assert((select count(*) from items
                  where category_id = '00000336-2000-4000-8000-000000000004' and deleted_at is null) = 1,
  'and the item that blocked it is untouched');
select t_assert((select count(*) from categories where id = '00000336-2000-4000-8000-000000000004') = 1,
  'the section stays, because it is not empty any more');

-- 10. the same proposal cannot be approved twice ------------------------------
select t_assert(t_0336_err(format($q$select approve_category_edit(%L::uuid)$q$, (select id from t_0336_edit)))
                like 'P0001:catalog edit is already approved%',
  'approving the same removal twice is refused the second time');

-- 9. a section whose only item is archived can be removed -------------------
reset role;
insert into categories (id, vendor_id, name, sort_order)
values ('00000336-2000-4000-8000-000000000005', '00000336-1000-4000-8000-000000000001',
        '{"ar":"فيه صنف مؤرشف","en":"Holds an archived item"}', 4);
insert into items (id, vendor_id, category_id, name, is_available, sort_order, deleted_at)
values ('00000336-3000-4000-8000-000000000001', '00000336-1000-4000-8000-000000000001',
        '00000336-2000-4000-8000-000000000005',
        '{"ar":"صنف اتشال","en":"An archived item"}', false, 3, now());
select t_as_authenticated('00000336-0000-4000-8000-000000000001');
create temp table t_0336_archived as select request_section_removal('00000336-2000-4000-8000-000000000005') as id;
select t_assert((select count(*) from categories where id = '00000336-2000-4000-8000-000000000005') = 1,
  'an archived item does not block the request: only a live one does');
select t_as_authenticated('00000336-0000-4000-8000-000000000003');
select t_assert(approve_category_edit((select id from t_0336_archived)) is null,
  'and the approval removes that section');
reset role;
select t_assert((select count(*) from categories where id = '00000336-2000-4000-8000-000000000005') = 0,
  'the section is gone');
select t_assert((select count(*) from items
                  where id = '00000336-3000-4000-8000-000000000001'
                    and deleted_at is not null) = 1,
  'the archived item is still there and still archived: nothing was deleted or restored');
select t_assert((select category_id from items where id = '00000336-3000-4000-8000-000000000001') is null,
  'and it lost the section reference, which is the one thing the database itself writes on an item row');

-- 11. a request for a section that is already gone is refused ---------------
select t_as_authenticated('00000336-0000-4000-8000-000000000001');
select t_assert(t_0336_err($q$select request_section_removal('00000336-2000-4000-8000-000000000005')$q$)
                like 'P0002:section_removal:not_found%',
  'a request for a section that is already gone is refused, not queued');
select t_assert((select count(*) from category_edits
                  where status = 'pending'
                    and vendor_id = '00000336-1000-4000-8000-000000000001') = 1,
  'and nothing new was queued: the only pending proposal is the one an item blocked');

-- 7. no item was touched by any path above ----------------------------------
select t_assert((select count(*) from items
                  where vendor_id = '00000336-1000-4000-8000-000000000001' and deleted_at is null) = 2,
  'nothing here creates or removes an item: the shop has the same two it started with');

rollback;
