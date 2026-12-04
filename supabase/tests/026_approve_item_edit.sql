-- 0032: only an admin approves; approving writes category, item and variants
-- once; rejecting closes the row. Runs as the authenticated role. Rolls back.
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;
insert into auth.users (id) values
  ('f6111111-1111-4111-8111-111111111111'),
  ('f6222222-2222-4222-8222-222222222222');
insert into users (id, auth_provider) values
  ('f6111111-1111-4111-8111-111111111111', 'google'),
  ('f6222222-2222-4222-8222-222222222222', 'google');
insert into user_roles (user_id, role, status) values
  ('f6111111-1111-4111-8111-111111111111', 'admin', 'approved'),
  ('f6222222-2222-4222-8222-222222222222', 'vendor_staff', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'restaurant', 'ap-a', '{"en": "A"}', 'active');
insert into vendor_staff (vendor_id, user_id) values
  ('f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'f6222222-2222-4222-8222-222222222222');
insert into item_edits (id, vendor_id, proposed, submitted_by) values
  ('f6e00000-0000-4000-8000-000000000001', 'f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
   '{"name": {"ar": "مارجريتا", "en": "Margherita"}, "category": {"ar": "بيتزا"}, "is_available": true, "photo_ref": null,
     "variants": [{"label": {"ar": "وسط"}, "price": 10000, "is_available": true},
                  {"label": {"ar": "كبير"}, "price": 14000, "is_available": false}]}',
   'f6222222-2222-4222-8222-222222222222'),
  ('f6e00000-0000-4000-8000-000000000002', 'f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
   '{"name": {"ar": "كولا"}, "category": {"ar": "بيتزا"}, "variants": [{"label": null, "price": 1500}]}',
   'f6222222-2222-4222-8222-222222222222'),
  ('f6e00000-0000-4000-8000-000000000003', 'f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
   '{"name": {"ar": "بدون سعر"}, "category": {"ar": "بيتزا"}, "variants": []}',
   'f6222222-2222-4222-8222-222222222222'),
  ('f6e00000-0000-4000-8000-000000000004', 'f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
   '{"name": {"ar": "سعر كسر"}, "category": {"ar": "بيتزا"}, "variants": [{"label": null, "price": 10.5}]}',
   'f6222222-2222-4222-8222-222222222222'),
  ('f6e00000-0000-4000-8000-000000000005', 'f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
   '{"name": {"ar": "هيترفض"}, "category": {"ar": "بيتزا"}, "variants": [{"label": null, "price": 100}]}',
   'f6222222-2222-4222-8222-222222222222');

create or replace function t_fails(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails(text, text) to authenticated;

-- the vendor cannot approve or reject, even their own row
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f6222222-2222-4222-8222-222222222222"}', false);
select t_assert(t_fails($q$select approve_item_edit('f6e00000-0000-4000-8000-000000000001')$q$, '42501'),
  'vendor cannot approve');
select t_assert(t_fails($q$select reject_item_edit('f6e00000-0000-4000-8000-000000000001')$q$, '42501'),
  'vendor cannot reject');
reset role;
select t_assert((select count(*) from items where vendor_id = 'f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') = 0,
  'nothing went live from the vendor attempts');

-- the admin approves: one category, one item, two variants, row closed
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"f6111111-1111-4111-8111-111111111111"}', false);
select approve_item_edit('f6e00000-0000-4000-8000-000000000001');
select t_assert((select count(*) from categories where vendor_id = 'f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') = 1,
  'approving creates the category');
select t_assert((select count(*) from items where vendor_id = 'f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') = 1,
  'approving creates one item');
select t_assert((select name ->> 'en' from items where vendor_id = 'f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') = 'Margherita',
  'the item has the proposed name');
select t_assert((select array_agg(v.price order by v.sort_order) from item_variants v join items i on i.id = v.item_id
                  where i.vendor_id = 'f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') = array[10000, 14000]::bigint[],
  'variants keep their piasters and order');
select t_assert((select status from item_edits where id = 'f6e00000-0000-4000-8000-000000000001') = 'approved'
                and (select reviewed_by from item_edits where id = 'f6e00000-0000-4000-8000-000000000001') = 'f6111111-1111-4111-8111-111111111111',
  'the row is approved by the admin');
select t_assert(t_fails($q$select approve_item_edit('f6e00000-0000-4000-8000-000000000001')$q$, 'P0001'),
  'approving twice is refused');

-- a second item in the same category reuses it; a plain item gets an empty-label variant
select approve_item_edit('f6e00000-0000-4000-8000-000000000002');
select t_assert((select count(*) from categories where vendor_id = 'f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') = 1,
  'the same category is reused');
select t_assert((select v.label from item_variants v join items i on i.id = v.item_id
                  where i.name ->> 'ar' = 'كولا') = '{}'::jsonb,
  'a plain item has one default variant');

-- bad proposals are refused and leave nothing behind
select t_assert(t_fails($q$select approve_item_edit('f6e00000-0000-4000-8000-000000000003')$q$, '22023'),
  'a proposal without variants is refused');
select t_assert(t_fails($q$select approve_item_edit('f6e00000-0000-4000-8000-000000000004')$q$, '22023'),
  'a fractional piaster price is refused');
select t_assert(t_fails($q$select approve_item_edit('f6e00000-0000-4000-8000-0000000000ff')$q$, 'P0002'),
  'an unknown edit is refused');
select t_assert((select count(*) from items where vendor_id = 'f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') = 2,
  'refused proposals created no items');

-- reject closes the row with the note and creates nothing
select reject_item_edit('f6e00000-0000-4000-8000-000000000005', '  price looks wrong ');
select t_assert((select status || '/' || review_note from item_edits where id = 'f6e00000-0000-4000-8000-000000000005') = 'rejected/price looks wrong',
  'rejecting records the status and the trimmed note');
select t_assert(t_fails($q$select reject_item_edit('f6e00000-0000-4000-8000-000000000005')$q$, 'P0001'),
  'rejecting twice is refused');
select t_assert((select count(*) from items where vendor_id = 'f6aaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa') = 2,
  'rejecting created no item');
reset role;
rollback;
