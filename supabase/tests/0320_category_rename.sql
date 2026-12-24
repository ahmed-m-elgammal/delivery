-- 0320: a vendor renames a catalog, an admin approves it, and nothing about a
-- catalog rename can be mistaken for an item proposal.
--
-- The two shapes live in two tables, so the point of this file is that the
-- vendor's door refuses what it cannot apply, that approving is the only thing
-- that changes categories.name, that the trail records it, and that a rename
-- queued in category_edits is invisible to the item approval queue.
-- Authenticated role, rolls back, no temp tables.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- A refusal that is not P0001 has no message to compare, so it is caught by its
-- sqlstate: the admin-only functions raise 42501 for a vendor (the shape 0116
-- uses).
create or replace function t_fails_0320(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_0320(text, text) to authenticated;

insert into auth.users (id) values
  ('f3201111-1111-4111-8111-111111111111'),
  ('f3202222-2222-4222-8222-222222222222'),
  ('f3203333-3333-4333-8333-333333333333');
insert into users (id, auth_provider) values
  ('f3201111-1111-4111-8111-111111111111', 'google'),
  ('f3202222-2222-4222-8222-222222222222', 'google'),
  ('f3203333-3333-4333-8333-333333333333', 'google');
insert into user_roles (user_id, role, status) values
  ('f3201111-1111-4111-8111-111111111111', 'admin', 'approved'),
  ('f3202222-2222-4222-8222-222222222222', 'vendor_staff', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('f320aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'restaurant', 'm320-a', '{"en": "A"}', 'active'),
  ('f320bbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'restaurant', 'm320-b', '{"en": "B"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('f320aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f3202222-2222-4222-8222-222222222222');
insert into categories (id, vendor_id, name, sort_order, is_active) values
  ('f320ca00-0000-4000-8000-000000000001', 'f320aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"ar": "مشاوي", "en": "Grills"}', 1, true),
  ('f320ca00-0000-4000-8000-000000000002', 'f320aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '{"ar": "مشروبات", "en": "Drinks"}', 2, true),
  ('f320cb00-0000-4000-8000-000000000001', 'f320bbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', '{"en": "Other shop"}', 1, true);
insert into items (id, vendor_id, category_id, name, sort_order) values
  ('f320a000-0000-4000-8000-000000000001', 'f320aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
   'f320ca00-0000-4000-8000-000000000001', '{"en": "Kebab"}', 1);
insert into item_variants (id, item_id, label, price, sort_order) values
  ('f320c000-0000-4000-8000-000000000001', 'f320a000-0000-4000-8000-000000000001', '{}', 14000, 1);

-- the vendor queues a rename of its own catalog
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f3202222-2222-4222-8222-222222222222"}', false);
select submit_category_rename('f320ca00-0000-4000-8000-000000000001', '{"ar": " مشاوي ", "en": "Grills and kebab"}');

select t_assert(
  (select status from category_edits where category_id = 'f320ca00-0000-4000-8000-000000000001') = 'pending',
  'a rename is queued as a pending row');
select t_assert(
  (select proposed -> 'name' ->> 'ar' from category_edits where category_id = 'f320ca00-0000-4000-8000-000000000001') = 'مشاوي',
  'the queued name is trimmed, not stored with the spaces the vendor typed');
select t_assert(
  (select name ->> 'en' from categories where id = 'f320ca00-0000-4000-8000-000000000001') = 'Grills',
  'queueing a rename changes nothing customers see');
select t_assert(
  (select count(*) from item_edits where vendor_id = 'f320aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') = 0,
  'a catalog rename writes no item_edits row, so the item queue cannot read it as a new item');

-- the door refuses what it cannot apply
select t_assert(t_ms($$select submit_category_rename('f320ca00-0000-4000-8000-000000000001', '{"en": "Second"}')$$)
                = 'category_rename:already_pending',
  'a second rename for the same catalog is refused while the first waits');
select t_assert(t_ms($$select submit_category_rename('f320ca00-0000-4000-8000-000000000002', '{}')$$)
                = 'category_rename:blank_name',
  'a name with nothing in either language is refused');
select t_assert(t_ms($$select submit_category_rename('f320ca00-0000-4000-8000-000000000002', '{"en": "   "}')$$)
                = 'category_rename:blank_name',
  'a name of spaces only is refused');
select t_assert(t_ms($$select submit_category_rename('f320ca00-0000-4000-8000-000000000002', '{"en": 4}')$$)
                = 'category_rename:invalid_name',
  'a name that is not text is refused');
select t_assert(t_ms($$select submit_category_rename('f320ca00-0000-4000-8000-000000000002', '"Drinks"')$$)
                = 'category_rename:invalid_name',
  'a proposal that is not an object is refused');
select t_assert(t_ms($$select submit_category_rename('f320cb00-0000-4000-8000-000000000001', '{"en": "Mine now"}')$$)
                = 'category_rename:not_allowed',
  'a vendor cannot rename another shop''s catalog');
select t_assert(t_ms($$select submit_category_rename('f320ffff-0000-4000-8000-000000000000', '{"en": "Gone"}')$$)
                = 'category_rename:not_found',
  'a catalog that does not exist is refused');

-- the row the vendor just wrote is readable by the vendor and by an admin only
select t_assert(
  (select count(*) from category_edits where category_id = 'f320ca00-0000-4000-8000-000000000001') = 1,
  'the vendor reads its own queued rename');

-- only an admin decides
select t_assert(t_fails_0320($q$select approve_category_edit((select id from category_edits limit 1))$q$, '42501'),
  'a vendor cannot approve its own rename');

reset role;
select set_config('request.jwt.claims', '{"sub":"f3201111-1111-4111-8111-111111111111"}', false);
set role authenticated;

select t_assert(
  (select count(*) from category_edits) = 1,
  'the admin reads every queued rename');

select approve_category_edit((select id from category_edits where category_id = 'f320ca00-0000-4000-8000-000000000001'));

select t_assert(
  (select name ->> 'en' from categories where id = 'f320ca00-0000-4000-8000-000000000001') = 'Grills and kebab',
  'approving writes the new name for customers');
select t_assert(
  (select name ->> 'ar' from categories where id = 'f320ca00-0000-4000-8000-000000000001') = 'مشاوي',
  'the language the vendor did not touch is kept as it was');
select t_assert(
  (select status from category_edits where category_id = 'f320ca00-0000-4000-8000-000000000001') = 'approved',
  'the proposal is closed as approved');
select t_assert(
  (select reviewed_by from category_edits where category_id = 'f320ca00-0000-4000-8000-000000000001')
    = 'f3201111-1111-4111-8111-111111111111',
  'the proposal names the admin who decided it');
select t_assert(
  (select count(*) from audit_log
    where action = 'admin_rename_category'
      and row_id = 'f320ca00-0000-4000-8000-000000000001') = 1,
  'the trail records the rename once');
select t_assert(
  (select diff ->> 'old_name_en' from audit_log where action = 'admin_rename_category') = 'Grills',
  'the trail says what the catalog was called before');
select t_assert(
  (select diff ->> 'name_en' from audit_log where action = 'admin_rename_category') = 'Grills and kebab',
  'the trail says what it is called now');

select t_assert(t_ms($$select approve_category_edit((select id from category_edits limit 1))$$)
                = 'catalog edit is already approved',
  'the same proposal cannot be approved twice');

-- the item queue is untouched by all of this: a catalog rename is not a new item
select t_assert(
  (select count(*) from item_edits where vendor_id = 'f320aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') = 0,
  'no item proposal was created by the rename or its approval');
select t_assert(
  (select count(*) from items where vendor_id = 'f320aaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') = 1,
  'no item was created by the rename or its approval');

-- a rejection closes the row and changes no name
reset role;
select set_config('request.jwt.claims', '{"sub":"f3202222-2222-4222-8222-222222222222"}', false);
set role authenticated;
select submit_category_rename('f320ca00-0000-4000-8000-000000000002', '{"en": "Drinks and juice"}');

reset role;
select set_config('request.jwt.claims', '{"sub":"f3201111-1111-4111-8111-111111111111"}', false);
set role authenticated;
select reject_category_edit((select id from category_edits where status = 'pending'), 'keep it short');
select t_assert(
  (select name ->> 'en' from categories where id = 'f320ca00-0000-4000-8000-000000000002') = 'Drinks',
  'a rejected rename leaves the name as it was');
select t_assert(
  (select status from category_edits where category_id = 'f320ca00-0000-4000-8000-000000000002') = 'rejected',
  'a rejected rename is closed as rejected');
select t_assert(
  (select review_note from category_edits where category_id = 'f320ca00-0000-4000-8000-000000000002') = 'keep it short',
  'the rejection keeps the admin''s note');
select t_assert(
  (select count(*) from audit_log where action = 'admin_rename_category') = 1,
  'a rejection writes no rename to the trail, because nothing changed');

-- and a vendor cannot reach the admin's decision functions at all
reset role;
select set_config('request.jwt.claims', '{"sub":"f3202222-2222-4222-8222-222222222222"}', false);
set role authenticated;
select t_assert(t_fails_0320($q$select reject_category_edit((select id from category_edits limit 1))$q$, '42501'),
  'a vendor cannot reject a rename');

rollback;
