-- 0341: a shop says what it is offering, an admin approves it, and only then
-- does a customer's card carry the claim.
--
-- Holds down: a vendor submits only for its own shop, in both languages and
-- inside a window that has not already passed; a vendor cannot approve its own
-- claim; a pending or rejected claim never reaches catalog_vendor_cards; an
-- approved one does, with its end time; an approved claim past its window is not
-- shown; a shop cannot carry two live claims; a reviewed row cannot be reviewed
-- again; and a customer cannot read the table itself.
-- Authenticated role, rolls back, no temp tables. Ids use the f341/fb34 prefix:
-- the suite runs one session and f320/f189/fb91 are taken.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

-- a call that is expected to raise P0001 returns its message, so the test can
-- compare the code the dashboards map to a localized line
create or replace function t_msg_0341(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_msg_0341(text) to authenticated;

-- a refusal that is not P0001 (the admin-only functions raise 42501) has no
-- message to compare, so it is caught by its sqlstate
create or replace function t_fails_0341(p_sql text, p_state text) returns boolean
language plpgsql as $f$
begin
  execute p_sql;
  return false;
exception when others then
  return sqlstate = p_state;
end $f$;
grant execute on function t_fails_0341(text, text) to authenticated;

insert into auth.users (id) values
  ('f3410000-0000-4000-8000-000000000001'),
  ('f3410000-0000-4000-8000-000000000002'),
  ('f3410000-0000-4000-8000-000000000003'),
  ('f3410000-0000-4000-8000-000000000004');
insert into users (id, auth_provider) values
  ('f3410000-0000-4000-8000-000000000001', 'google'),
  ('f3410000-0000-4000-8000-000000000002', 'google'),
  ('f3410000-0000-4000-8000-000000000003', 'google'),
  ('f3410000-0000-4000-8000-000000000004', 'google');
-- 1 is the admin, 2 owns shop A, 3 owns shop B, 4 is a customer
insert into user_roles (user_id, role, status) values
  ('f3410000-0000-4000-8000-000000000001', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status) values
  ('fb340000-0000-4000-8000-00000000000a', 'restaurant', 'o341-a',
   '{"ar": "أ", "en": "A"}', 'active'),
  ('fb340000-0000-4000-8000-00000000000b', 'restaurant', 'o341-b',
   '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min) values
  ('fb350000-0000-4000-8000-00000000000a', 'fb340000-0000-4000-8000-00000000000a',
   'Main', 'Main St', 20),
  ('fb350000-0000-4000-8000-00000000000b', 'fb340000-0000-4000-8000-00000000000b',
   'Other', 'Other St', 25);
insert into vendor_staff (vendor_id, user_id) values
  ('fb340000-0000-4000-8000-00000000000a', 'f3410000-0000-4000-8000-000000000002'),
  ('fb340000-0000-4000-8000-00000000000b', 'f3410000-0000-4000-8000-000000000003');

-- ---- the shop submits its own claim -------------------------------------
select t_as_authenticated('f3410000-0000-4000-8000-000000000002');

select t_assert(
  t_msg_0341($q$select submit_vendor_offer(
      'fb340000-0000-4000-8000-00000000000a',
      '{"ar": "خصم 20% على المنيو", "en": "20% off the menu"}',
      now(), now() + interval '2 days')$q$) = 'ok',
  'a vendor submits an offer for its own shop');
select t_assert(
  (select status from vendor_offers
    where vendor_id = 'fb340000-0000-4000-8000-00000000000a') = 'pending',
  'a submitted offer waits for review');
select t_assert(
  (select submitted_by from vendor_offers
    where vendor_id = 'fb340000-0000-4000-8000-00000000000a')
  = 'f3410000-0000-4000-8000-000000000002',
  'the row records who submitted it');
-- audit_log is the admin's to read (policy audit_log_admin), so the trail is
-- asked for as the admin, and the vendor takes the session back afterwards for
-- the refusals below
select t_as_authenticated('f3410000-0000-4000-8000-000000000001');
select t_assert(
  (select count(*) from audit_log
    where action = 'vendor_offer_submitted'
      and row_id = (select id::text from vendor_offers
                     where vendor_id = 'fb340000-0000-4000-8000-00000000000a')) = 1,
  'the submission is in the audit trail, and an admin reads it');
select t_as_authenticated('f3410000-0000-4000-8000-000000000002');

-- ---- what the vendor door refuses --------------------------------------
select t_assert(
  t_msg_0341($q$select submit_vendor_offer(
      'fb340000-0000-4000-8000-00000000000b',
      '{"ar": "عرض", "en": "deal"}', now(), now() + interval '1 day')$q$)
  = 'offer:not_your_vendor',
  'a vendor cannot put a claim on another shop');
select t_assert(
  t_msg_0341($q$select submit_vendor_offer(
      'fb340000-0000-4000-8000-00000000000a',
      '{"en": "20% off"}', now(), now() + interval '1 day')$q$)
  = 'offer:label_needs_both_languages',
  'an offer with no Arabic is refused');
select t_assert(
  t_msg_0341($q$select submit_vendor_offer(
      'fb340000-0000-4000-8000-00000000000a',
      '{"ar": "عرض", "en": "deal"}', now() + interval '2 days', now() + interval '1 day')$q$)
  = 'offer:invalid_window',
  'a window that ends before it starts is refused');
select t_assert(
  t_msg_0341($q$select submit_vendor_offer(
      'fb340000-0000-4000-8000-00000000000a',
      '{"ar": "عرض", "en": "deal"}', now() - interval '2 days', now() - interval '1 day')$q$)
  = 'offer:already_over',
  'an offer that is already over is refused');
select t_assert(
  t_fails_0341($q$select review_vendor_offer(
      (select id from vendor_offers
        where vendor_id = 'fb340000-0000-4000-8000-00000000000a'), true)$q$, '42501'),
  'a vendor cannot approve its own claim');

-- ---- the customer read, before and after the review --------------------
select t_assert(
  (select offer_label from catalog_vendor_cards()
    where vendor_id = 'fb340000-0000-4000-8000-00000000000a') is null,
  'a pending offer is invisible to the app');

select t_as_authenticated('f3410000-0000-4000-8000-000000000001');
select t_assert(
  (select review_vendor_offer(
     (select id from vendor_offers
       where vendor_id = 'fb340000-0000-4000-8000-00000000000a'), true)) = 'approved',
  'the admin approves the claim');
select t_assert(
  (select reviewed_by from vendor_offers
    where vendor_id = 'fb340000-0000-4000-8000-00000000000a')
  = 'f3410000-0000-4000-8000-000000000001',
  'the row records who reviewed it');
select t_assert(
  (select offer_label ->> 'en' from catalog_vendor_cards()
    where vendor_id = 'fb340000-0000-4000-8000-00000000000a') = '20% off the menu',
  'the approved offer reaches the card');
select t_assert(
  (select offer_label ->> 'ar' from catalog_vendor_cards()
    where vendor_id = 'fb340000-0000-4000-8000-00000000000a') = 'خصم 20% على المنيو',
  'the card carries the Arabic side too');
select t_assert(
  (select offer_ends_at is not null from catalog_vendor_cards()
    where vendor_id = 'fb340000-0000-4000-8000-00000000000a'),
  'the card carries when the offer ends');

-- ---- one live claim per shop -------------------------------------------
-- vendor_offers has read policies only: the two functions are the doors a
-- client writes through, so the rows this file needs for its own setup are
-- written by the session owner and then the roles come back
reset role;
insert into vendor_offers (vendor_id, label, starts_at, ends_at) values
  ('fb340000-0000-4000-8000-00000000000a', '{"ar": "جديد", "en": "new"}',
   now(), now() + interval '3 days');
select t_as_authenticated('f3410000-0000-4000-8000-000000000001');
select t_assert(
  t_msg_0341($q$select review_vendor_offer(
      (select id from vendor_offers
        where vendor_id = 'fb340000-0000-4000-8000-00000000000a' and status = 'pending'),
      true)$q$) = 'offer:one_live_offer_per_shop',
  'a shop cannot carry two live claims');

-- ---- a rejected claim, and an approved one past its window -------------
select t_as_authenticated('f3410000-0000-4000-8000-000000000003');
select submit_vendor_offer('fb340000-0000-4000-8000-00000000000b',
  '{"ar": "عرض", "en": "deal"}', now(), now() + interval '1 day');
select t_as_authenticated('f3410000-0000-4000-8000-000000000001');
select review_vendor_offer(
  (select id from vendor_offers
    where vendor_id = 'fb340000-0000-4000-8000-00000000000b' and status = 'pending'), false);
select t_assert(
  (select offer_label from catalog_vendor_cards()
    where vendor_id = 'fb340000-0000-4000-8000-00000000000b') is null,
  'a rejected claim never reaches the app');

reset role;
insert into vendor_offers (vendor_id, label, starts_at, ends_at, status) values
  ('fb340000-0000-4000-8000-00000000000b', '{"ar": "قديم", "en": "old"}',
   now() - interval '3 days', now() - interval '1 day', 'approved');
select t_assert(
  (select offer_label from catalog_vendor_cards()
    where vendor_id = 'fb340000-0000-4000-8000-00000000000b') is null,
  'an approved offer past its end is not shown');

-- a reviewed row cannot be reviewed twice
select t_as_authenticated('f3410000-0000-4000-8000-000000000001');
select t_assert(
  t_msg_0341($q$select review_vendor_offer(
      (select id from vendor_offers
        where vendor_id = 'fb340000-0000-4000-8000-00000000000a' and status = 'approved'),
      true)$q$) = 'offer:already_reviewed',
  'an approved claim cannot be approved again');

-- ---- a customer cannot read the table itself ---------------------------
reset role;
grant select on vendor_offers to anon;
select t_as_anon();
select t_assert((select count(*) from vendor_offers) = 0,
  'a customer reads no offer row directly; the card read is the only door');

rollback;
