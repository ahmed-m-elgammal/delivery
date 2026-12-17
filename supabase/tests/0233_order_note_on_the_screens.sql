-- 0233/0234: the customer's note reaches the three readers, and nobody else.
--
-- The web and Dart tests parse recorded payloads, so they prove the client's
-- half and nothing about the SQL. This proves the functions: the owning vendor
-- gets the order note and each line's note, an admin gets them, the assigned
-- rider gets the order note, a rider who does not carry the bag and the open
-- pool get nothing, and a blank note comes back null rather than ''.
--
-- Runs as the authenticated role and rolls back. Rows are inserted directly
-- with ids no other test uses.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('f3a00000-0000-4000-8000-000000000001'),
  ('f3a00000-0000-4000-8000-000000000002'),
  ('f3a00000-0000-4000-8000-000000000003'),
  ('f3a00000-0000-4000-8000-000000000004'),
  ('f3a00000-0000-4000-8000-000000000005'),
  ('f3a00000-0000-4000-8000-000000000006');
insert into users (id, auth_provider, profile_complete, display_name, phone) values
  ('f3a00000-0000-4000-8000-000000000001', 'google', true, 'Vendor A owner', '01000000201'),
  ('f3a00000-0000-4000-8000-000000000002', 'google', true, 'Vendor B owner', '01000000202'),
  ('f3a00000-0000-4000-8000-000000000003', 'google', true, 'Note Customer', '01000000203'),
  ('f3a00000-0000-4000-8000-000000000004', 'google', true, 'Note Admin', '01000000204'),
  ('f3a00000-0000-4000-8000-000000000005', 'google', true, 'Rider Carrying', '01000000205'),
  ('f3a00000-0000-4000-8000-000000000006', 'google', true, 'Rider Other', '01000000206');
insert into user_roles (user_id, role, status) values
  ('f3a00000-0000-4000-8000-000000000004', 'admin', 'approved'),
  ('f3a00000-0000-4000-8000-000000000005', 'rider', 'approved'),
  ('f3a00000-0000-4000-8000-000000000006', 'rider', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('f3a10000-0000-4000-8000-00000000000a', 'restaurant', 'note-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('f3a10000-0000-4000-8000-00000000000b', 'restaurant', 'note-b', '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('f3a20000-0000-4000-8000-00000000000a', 'f3a10000-0000-4000-8000-00000000000a', 'main', 20),
  ('f3a20000-0000-4000-8000-00000000000b', 'f3a10000-0000-4000-8000-00000000000b', 'main', 20);
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('f3a10000-0000-4000-8000-00000000000a', 'f3a00000-0000-4000-8000-000000000001', 'owner'),
  ('f3a10000-0000-4000-8000-00000000000b', 'f3a00000-0000-4000-8000-000000000002', 'owner');

-- three orders: one with a note, one whose note is only spaces, one with none
insert into orders (id, customer_id, address_line, address_phone, needs_confirmation_call, note) values
  ('f3a30000-0000-4000-8000-000000000001', 'f3a00000-0000-4000-8000-000000000003', 'El Salam St', '01099999921', false, 'Ring twice, the lift is broken.'),
  ('f3a30000-0000-4000-8000-000000000002', 'f3a00000-0000-4000-8000-000000000003', 'El Bahr St', null, false, '   '),
  ('f3a30000-0000-4000-8000-000000000003', 'f3a00000-0000-4000-8000-000000000003', 'El Nil St', null, false, null);
insert into order_parts (id, order_id, vendor_id, branch_id, fulfilment, delivery_mode, flow_code, status_code, items_total, prep_time_min, rider_id) values
  ('f3a40000-0000-4000-8000-000000000001', 'f3a30000-0000-4000-8000-000000000001', 'f3a10000-0000-4000-8000-00000000000a', 'f3a20000-0000-4000-8000-00000000000a', 'delivery', 'platform_riders', 'delivery_platform', 'ready', 5000, 20, 'f3a00000-0000-4000-8000-000000000005'),
  ('f3a40000-0000-4000-8000-000000000002', 'f3a30000-0000-4000-8000-000000000002', 'f3a10000-0000-4000-8000-00000000000a', 'f3a20000-0000-4000-8000-00000000000a', 'delivery', 'platform_riders', 'delivery_platform', 'ready', 1000, 20, 'f3a00000-0000-4000-8000-000000000005'),
  ('f3a40000-0000-4000-8000-000000000003', 'f3a30000-0000-4000-8000-000000000003', 'f3a10000-0000-4000-8000-00000000000a', 'f3a20000-0000-4000-8000-00000000000a', 'delivery', 'platform_riders', 'delivery_platform', 'ready', 1000, 20, 'f3a00000-0000-4000-8000-000000000005');
insert into order_events (order_id, part_id, status_code, actor_role)
  select order_id, id, 'placed', 'system' from order_parts where id::text like 'f3a40000-%';
-- created_at is set explicitly: the card orders its lines by (created_at, id),
-- and rows inserted in one statement share now(), so a tie would be broken by
-- a random uuid and the line order would differ run to run
insert into order_items (part_id, item_name, quantity, unit_price, line_total, note, created_at) values
  ('f3a40000-0000-4000-8000-000000000001', '{"ar": "شاورما", "en": "Shawarma"}', 2, 2000, 4000, 'No onions, please', now() - interval '2 minutes'),
  ('f3a40000-0000-4000-8000-000000000001', '{"ar": "بيبسي", "en": "Pepsi"}', 1, 1000, 1000, '   ', now() - interval '1 minute'),
  ('f3a40000-0000-4000-8000-000000000002', '{"ar": "كشري", "en": "Koshari"}', 1, 1000, 1000, null, now() - interval '1 minute'),
  ('f3a40000-0000-4000-8000-000000000003', '{"ar": "مياه", "en": "Water"}', 1, 1000, 1000, null, now() - interval '1 minute');

create or replace function t_note(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_note(text) to authenticated;

set role authenticated;

-- the owning vendor: the order's note, and each line's own note
select set_config('request.jwt.claims', '{"sub":"f3a00000-0000-4000-8000-000000000001"}', false);
create temp table note_vendor as
  select vendor_board_card('f3a40000-0000-4000-8000-000000000001') as c;
grant select on note_vendor to authenticated;
select t_assert((select c ->> 'note' from note_vendor) = 'Ring twice, the lift is broken.',
  'the vendor card carries the order note (0233)');
select t_assert((select c -> 'lines' -> 0 ->> 'note' from note_vendor) = 'No onions, please',
  'a line note rides with its own line');
select t_assert((select c -> 'lines' -> 0 ->> 'name_en' from note_vendor) = 'Shawarma',
  'the note is on the line that carried it, not merely somewhere on the card');
select t_assert((select c -> 'lines' -> 1 ->> 'note' from note_vendor) is null,
  'a blank line note is null, not an empty string');
select t_assert((vendor_board_card('f3a40000-0000-4000-8000-000000000002') ->> 'note') is null,
  'an order whose note is only spaces reads null on the card');
select t_assert((vendor_board_card('f3a40000-0000-4000-8000-000000000003') ->> 'note') is null,
  'an order with no note reads null on the card');

-- a vendor that does not own the bag gets no card at all
select set_config('request.jwt.claims', '{"sub":"f3a00000-0000-4000-8000-000000000002"}', false);
select t_assert(vendor_board_card('f3a40000-0000-4000-8000-000000000001') is null,
  'another vendor''s card is null, so its note is not readable either');

-- the admin: the order's note and the previewed lines' notes
select set_config('request.jwt.claims', '{"sub":"f3a00000-0000-4000-8000-000000000004"}', false);
create temp table note_admin as select admin_order_row('f3a30000-0000-4000-8000-000000000001') as r;
grant select on note_admin to authenticated;
select t_assert((select r ->> 'note' from note_admin) = 'Ring twice, the lift is broken.',
  'the admin row carries the order note (0233)');
select t_assert((select r -> 'itemPreview' -> 0 ->> 'note' from note_admin) = 'No onions, please',
  'the admin preview carries the line note against its line');
select t_assert((select r -> 'itemPreview' -> 0 ->> 'nameEn' from note_admin) = 'Shawarma',
  'the admin preview note sits on the line it belongs to');
select t_assert((admin_order_row('f3a30000-0000-4000-8000-000000000002') ->> 'note') is null,
  'a blank note is null on the admin row');

-- a plain signed-in user cannot read the admin row at all
select set_config('request.jwt.claims', '{"sub":"f3a00000-0000-4000-8000-000000000003"}', false);
select t_assert(t_note($q$select admin_order_row('f3a30000-0000-4000-8000-000000000001')$q$) = 'admin_orders:not_admin',
  'a customer cannot read the admin row, so the note is not theirs to read');

-- the rider carrying the bag: the order's note
select set_config('request.jwt.claims', '{"sub":"f3a00000-0000-4000-8000-000000000005"}', false);
select t_assert((rider_card_json('f3a40000-0000-4000-8000-000000000001') ->> 'note') = 'Ring twice, the lift is broken.',
  'the assigned rider sees the order note (0234)');
select t_assert((rider_card_json('f3a40000-0000-4000-8000-000000000002') ->> 'note') is null,
  'a blank note is null on the rider card');

-- another rider: no card, and the open pool carries no note at all
select set_config('request.jwt.claims', '{"sub":"f3a00000-0000-4000-8000-000000000006"}', false);
select t_assert(rider_card_json('f3a40000-0000-4000-8000-000000000001') is null,
  'a rider who does not carry the bag sees no card');
select t_assert(not exists (
    select 1 from jsonb_array_elements(coalesce(rider_pool() -> 'orders', '[]'::jsonb)) o
     where o ? 'note'),
  'the open pool carries no note');

-- the day row: the note stays with the order after it closes, so a complaint
-- from this morning is read back from the history rather than a live card
select set_config('request.jwt.claims', '{"sub":"f3a00000-0000-4000-8000-000000000001"}', false);
create temp table note_day as
  select vendor_order_history('f3a20000-0000-4000-8000-00000000000a') as h;
grant select on note_day to authenticated;
select t_assert((
    select r ->> 'note'
      from note_day, jsonb_array_elements(note_day.h -> 'orders') r
     where r ->> 'part_id' = 'f3a40000-0000-4000-8000-000000000001') = 'Ring twice, the lift is broken.',
  'the day row carries the order note (0233)');
select t_assert((
    select r ->> 'note'
      from note_day, jsonb_array_elements(note_day.h -> 'orders') r
     where r ->> 'part_id' = 'f3a40000-0000-4000-8000-000000000002') is null,
  'a note that is only spaces reads null on the day row');
select t_assert((
    select r ->> 'note'
      from note_day, jsonb_array_elements(note_day.h -> 'orders') r
     where r ->> 'part_id' = 'f3a40000-0000-4000-8000-000000000003') is null,
  'an order with no note reads null on the day row');
-- and the day is not readable by a vendor that does not own the branch
select set_config('request.jwt.claims', '{"sub":"f3a00000-0000-4000-8000-000000000002"}', false);
select t_assert(t_note($q$select vendor_order_history('f3a20000-0000-4000-8000-00000000000a')$q$) = 'vendor_order:not_your_order',
  'another vendor cannot read the day, so its notes are not theirs either');

reset role;
drop table note_vendor, note_admin, note_day;
rollback;
