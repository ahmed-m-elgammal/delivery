-- 0189: a vendor sets only its own logo and cover, and only to a picture the
-- gateway could have stored for that same vendor.
-- Holds down: set_vendor_branding writes logo_key and cover_key for a member of
-- the vendor and nobody else, refuses a key shaped for another vendor or not
-- shaped like the gateway's at all, clears a slot on an empty key, and
-- catalog_vendor_cards hands both keys to the customer app. Runs as the
-- authenticated role, rolls back. Ids use the fb9 prefix: fb5 is 044 and the
-- suite runs one session.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fb900000-0000-4000-8000-000000000001'),
  ('fb900000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, phone) values
  ('fb900000-0000-4000-8000-000000000001', 'google', true, '01000089001'),
  ('fb900000-0000-4000-8000-000000000002', 'google', true, '01000089002');
insert into vendors (id, type_code, slug, name, status) values
  ('fb910000-0000-4000-8000-00000000000a', 'restaurant', 'br-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('fb910000-0000-4000-8000-00000000000b', 'restaurant', 'br-b', '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min) values
  ('fb920000-0000-4000-8000-00000000000a', 'fb910000-0000-4000-8000-00000000000a', 'Main', 'Main St', 20),
  ('fb920000-0000-4000-8000-00000000000b', 'fb910000-0000-4000-8000-00000000000b', 'Other', 'Other St', 20);
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fb910000-0000-4000-8000-00000000000a', 'fb900000-0000-4000-8000-000000000001', 'owner'),
  ('fb910000-0000-4000-8000-00000000000b', 'fb900000-0000-4000-8000-000000000002', 'owner');

-- the error message a call answers with, or 'ok'
create or replace function t_vb_0189(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_vb_0189(text) to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb900000-0000-4000-8000-000000000001"}', false);

-- the vendor's own logo, in the one shape the gateway writes
select t_assert(set_vendor_branding('fb910000-0000-4000-8000-00000000000a', 'logo',
  'brands/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000001.jpg')
  = 'brands/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000001.jpg',
  'the saved key is returned');
select t_assert((select logo_key from vendors where id = 'fb910000-0000-4000-8000-00000000000a')
  = 'brands/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000001.jpg',
  'the logo key is saved');
select t_assert((select cover_key from vendors where id = 'fb910000-0000-4000-8000-00000000000a') is null,
  'a logo upload leaves the cover alone');

-- the cover is a separate slot, and a png is as good as a jpg
select set_vendor_branding('fb910000-0000-4000-8000-00000000000a', 'cover',
  'brands/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000002.png');
select t_assert((select cover_key from vendors where id = 'fb910000-0000-4000-8000-00000000000a')
  = 'brands/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000002.png',
  'the cover key is saved beside the logo');
select t_assert((select logo_key from vendors where id = 'fb910000-0000-4000-8000-00000000000a')
  = 'brands/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000001.jpg',
  'a cover upload leaves the logo alone');

-- someone else's vendor, and someone else's picture, are both refused
select t_assert(t_vb_0189($q$select set_vendor_branding('fb910000-0000-4000-8000-00000000000b', 'logo',
  'brands/fb910000-0000-4000-8000-00000000000b/6f1d6c2e-0000-4000-8000-000000000003.jpg')$q$)
  = 'vendor_branding:not_your_vendor', 'a vendor cannot set another vendor''s logo');
select t_assert(t_vb_0189($q$select set_vendor_branding('fb910000-0000-4000-8000-00000000000a', 'logo',
  'brands/fb910000-0000-4000-8000-00000000000b/6f1d6c2e-0000-4000-8000-000000000004.jpg')$q$)
  = 'vendor_branding:invalid_key', 'a key filed under another vendor is refused');

-- anything the gateway would not have written is refused too
select t_assert(t_vb_0189($q$select set_vendor_branding('fb910000-0000-4000-8000-00000000000a', 'logo',
  'menus/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000005.jpg')$q$)
  = 'vendor_branding:invalid_key', 'a menu photo key is not a logo');
select t_assert(t_vb_0189($q$select set_vendor_branding('fb910000-0000-4000-8000-00000000000a', 'logo',
  'brands/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000006.gif')$q$)
  = 'vendor_branding:invalid_key', 'a type the gateway never stores is refused');
select t_assert(t_vb_0189($q$select set_vendor_branding('fb910000-0000-4000-8000-00000000000a', 'logo',
  'brands/fb910000-0000-4000-8000-00000000000a/../../../secrets.jpg')$q$)
  = 'vendor_branding:invalid_key', 'a path that climbs out is refused');
select t_assert(t_vb_0189($q$select set_vendor_branding('fb910000-0000-4000-8000-00000000000a', 'banner',
  'brands/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000007.jpg')$q$)
  = 'vendor_branding:invalid_kind', 'there are two slots, not three');

-- the row is untouched by every refusal above
select t_assert((select logo_key from vendors where id = 'fb910000-0000-4000-8000-00000000000a')
  = 'brands/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000001.jpg',
  'a refused call leaves the saved logo in place');

-- clearing a slot goes back to the placeholder
select set_vendor_branding('fb910000-0000-4000-8000-00000000000a', 'logo', null);
select t_assert((select logo_key from vendors where id = 'fb910000-0000-4000-8000-00000000000a') is null,
  'a null key clears the logo');
select set_vendor_branding('fb910000-0000-4000-8000-00000000000a', 'logo',
  'brands/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000008.webp');
select set_vendor_branding('fb910000-0000-4000-8000-00000000000a', 'logo', '   ');
select t_assert((select logo_key from vendors where id = 'fb910000-0000-4000-8000-00000000000a') is null,
  'a blank key clears it as well as a null one');

-- the customer app reads both keys from the one call it already makes
select set_vendor_branding('fb910000-0000-4000-8000-00000000000a', 'logo',
  'brands/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000009.jpg');
reset role;
set role anon;
select t_assert(
  (select logo_key from catalog_vendor_cards('fb910000-0000-4000-8000-00000000000a'))
  = 'brands/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000009.jpg',
  'a card carries the logo key to an anonymous customer');
select t_assert(
  (select cover_key from catalog_vendor_cards('fb910000-0000-4000-8000-00000000000a'))
  = 'brands/fb910000-0000-4000-8000-00000000000a/6f1d6c2e-0000-4000-8000-000000000002.png',
  'a card carries the cover key too');
select t_assert((select count(*) from catalog_vendor_cards()) >= 2,
  'the list still answers every active vendor');

-- signed out, and a role that was never granted the function
reset role;
set role authenticated;
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_vb_0189($q$select set_vendor_branding('fb910000-0000-4000-8000-00000000000a', 'logo', null)$q$)
  = 'vendor_branding:not_signed_in', 'a signed-out call is refused');
select t_assert(not has_function_privilege('anon', 'set_vendor_branding(uuid, text, text)', 'execute'),
  'anon cannot call it');
select t_assert(has_function_privilege('authenticated', 'set_vendor_branding(uuid, text, text)', 'execute'),
  'a signed-in session can');
reset role;
drop function t_vb_0189(text);
rollback;
