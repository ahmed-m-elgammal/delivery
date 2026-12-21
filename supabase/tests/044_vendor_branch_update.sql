-- 0051: a vendor writes only its own branch, and only the columns it may.
reset role;
begin;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fb510000-0000-4000-8000-000000000001'),
  ('fb510000-0000-4000-8000-000000000002');
insert into users (id, auth_provider, profile_complete, phone) values
  ('fb510000-0000-4000-8000-000000000001', 'google', true, '01000051001'),
  ('fb510000-0000-4000-8000-000000000002', 'google', true, '01000051002');
insert into vendors (id, type_code, slug, name, status) values
  ('fb511000-0000-4000-8000-00000000000a', 'restaurant', 'ub-a', '{"ar": "أ", "en": "A"}', 'active'),
  ('fb511000-0000-4000-8000-00000000000b', 'restaurant', 'ub-b', '{"ar": "ب", "en": "B"}', 'active');
insert into vendor_branches (id, vendor_id, name, address, prep_time_min) values
  ('fb512000-0000-4000-8000-00000000000a', 'fb511000-0000-4000-8000-00000000000a', 'old', 'old street', 20),
  ('fb512000-0000-4000-8000-00000000000b', 'fb511000-0000-4000-8000-00000000000b', 'other', 'other street', 30);
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fb511000-0000-4000-8000-00000000000a', 'fb510000-0000-4000-8000-000000000001', 'owner'),
  ('fb511000-0000-4000-8000-00000000000b', 'fb510000-0000-4000-8000-000000000002', 'owner');

-- the error message a call answers with, or 'ok'
create or replace function t_ub_044(p_sql text) returns text
language plpgsql as $f$
begin
  execute p_sql;
  return 'ok';
exception when sqlstate 'P0001' then
  return sqlerrm;
end $f$;
grant execute on function t_ub_044(text) to authenticated;

create temp table ub_result (r jsonb);
grant all on ub_result to authenticated;

set role authenticated;
select set_config('request.jwt.claims', '{"sub":"fb510000-0000-4000-8000-000000000001"}', false);

insert into ub_result select update_vendor_branch('fb512000-0000-4000-8000-00000000000a',
  '{"ar": "فرع السلام", "en": "El Salam"}', '{"ar": "٧ شارع التحرير", "en": "7 El Tahrir St"}',
  array['+20 100 000 0000', '0100-000-0001'], 35);
select t_assert((select r ->> 'prep_time_min' from ub_result) = '35', 'the saved row is returned');
select t_assert((select name_i18n ->> 'ar' from vendor_branches where id = 'fb512000-0000-4000-8000-00000000000a') = 'فرع السلام',
  'the Arabic name is saved');
select t_assert((select name_i18n ->> 'en' from vendor_branches where id = 'fb512000-0000-4000-8000-00000000000a') = 'El Salam',
  'the English name is saved apart from it');
select t_assert((select address_i18n ->> 'en' from vendor_branches where id = 'fb512000-0000-4000-8000-00000000000a') = '7 El Tahrir St',
  'the English address is saved');
select t_assert((select phones from vendor_branches where id = 'fb512000-0000-4000-8000-00000000000a')
                = array['+201000000000', '01000000001'], 'phones are stored without spaces and dashes');
select t_assert((select name from vendor_branches where id = 'fb512000-0000-4000-8000-00000000000a') = 'فرع السلام',
  'the text name follows the Arabic name, which the customer app reads');
select t_assert((select address from vendor_branches where id = 'fb512000-0000-4000-8000-00000000000a') = '٧ شارع التحرير',
  'the text address follows the Arabic address, which the customer app reads');
select t_assert((select prep_time_min from vendor_branches where id = 'fb512000-0000-4000-8000-00000000000a') = 35,
  'the prep time is saved');
select t_assert((select is_active from vendor_branches where id = 'fb512000-0000-4000-8000-00000000000a'),
  'is_active is untouched');

-- an empty Arabic name falls back to the English one in the text column
select update_vendor_branch('fb512000-0000-4000-8000-00000000000a',
  '{"ar": "", "en": "Branch"}', '{"ar": "", "en": ""}', '{}', 5);
select t_assert((select name from vendor_branches where id = 'fb512000-0000-4000-8000-00000000000a') = 'Branch',
  'name falls back to the English text');
select t_assert((select address from vendor_branches where id = 'fb512000-0000-4000-8000-00000000000a') is null,
  'an empty address is null in the text column');

-- bad values are refused and the row stays as it was
select t_assert(t_ub_044($q$select update_vendor_branch('fb512000-0000-4000-8000-00000000000a',
  '{"ar": "", "en": " "}', '{"ar": "", "en": ""}', '{}', 20)$q$) = 'update_branch:invalid_name', 'a branch needs a name');
select t_assert(t_ub_044($q$select update_vendor_branch('fb512000-0000-4000-8000-00000000000a',
  '{"ar": "x"}', '{"ar": "", "en": ""}', '{}', 20)$q$) = 'update_branch:invalid_name', 'both language keys are required');
select t_assert(t_ub_044($q$select update_vendor_branch('fb512000-0000-4000-8000-00000000000a',
  '{"ar": "x", "en": "x"}', '"street"', '{}', 20)$q$) = 'update_branch:invalid_address', 'the address is an object');
select t_assert(t_ub_044($q$select update_vendor_branch('fb512000-0000-4000-8000-00000000000a',
  '{"ar": "x", "en": "x"}', '{"ar": "", "en": ""}', array['abc'], 20)$q$) = 'update_branch:invalid_phones', 'a phone must be digits');
select t_assert(t_ub_044($q$select update_vendor_branch('fb512000-0000-4000-8000-00000000000a',
  '{"ar": "x", "en": "x"}', '{"ar": "", "en": ""}', array['٠١٠٠٠٠٠٠٠٠١'], 20)$q$) = 'update_branch:invalid_phones',
  'Arabic-Indic digits are not a stored phone');
select t_assert(t_ub_044($q$select update_vendor_branch('fb512000-0000-4000-8000-00000000000a',
  '{"ar": "x", "en": "x"}', '{"ar": "", "en": ""}', array['01000000001', '0100 000 0001'], 20)$q$) = 'update_branch:invalid_phones',
  'the same number twice is refused');
select t_assert(t_ub_044($q$select update_vendor_branch('fb512000-0000-4000-8000-00000000000a',
  '{"ar": "x", "en": "x"}', '{"ar": "", "en": ""}', array['01000000001','01000000002','01000000003','01000000004','01000000005','01000000006'], 20)$q$)
  = 'update_branch:invalid_phones', 'six numbers are too many');
select t_assert(t_ub_044($q$select update_vendor_branch('fb512000-0000-4000-8000-00000000000a',
  '{"ar": "x", "en": "x"}', '{"ar": "", "en": ""}', '{}', 4)$q$) = 'update_branch:invalid_prep_time', 'under the setting minimum');
select t_assert(t_ub_044($q$select update_vendor_branch('fb512000-0000-4000-8000-00000000000a',
  '{"ar": "x", "en": "x"}', '{"ar": "", "en": ""}', '{}', 121)$q$) = 'update_branch:invalid_prep_time', 'over the setting maximum');
select t_assert((select prep_time_min from vendor_branches where id = 'fb512000-0000-4000-8000-00000000000a') = 5,
  'refused saves left the row alone');

-- another vendor's branch and a missing one
select t_assert(t_ub_044($q$select update_vendor_branch('fb512000-0000-4000-8000-00000000000b',
  '{"ar": "x", "en": "x"}', '{"ar": "", "en": ""}', '{}', 20)$q$) = 'update_branch:not_your_branch', 'not another vendor''s branch');
select t_assert(t_ub_044($q$select update_vendor_branch('fb512000-0000-4000-8000-0000000000ff',
  '{"ar": "x", "en": "x"}', '{"ar": "", "en": ""}', '{}', 20)$q$) = 'update_branch:branch_not_found', 'no such branch');
select t_assert((select prep_time_min from vendor_branches where id = 'fb512000-0000-4000-8000-00000000000b') = 30,
  'the other branch is unchanged');

-- a direct update cannot touch the row: there is no update policy
update vendor_branches set is_active = false, prep_time_min = 99 where id = 'fb512000-0000-4000-8000-00000000000a';
select t_assert((select is_active and prep_time_min = 5 from vendor_branches where id = 'fb512000-0000-4000-8000-00000000000a'),
  'a direct update changes nothing');

-- the two copies cannot drift: a text edit outside the function clears the jsonb,
-- a jsonb edit outside it rewrites the text
reset role;
update vendor_branches set name = 'edited', address = 'edited street'
 where id = 'fb512000-0000-4000-8000-00000000000a';
select t_assert((select name_i18n is null and address_i18n is null from vendor_branches
                  where id = 'fb512000-0000-4000-8000-00000000000a'),
  'a text edit clears the jsonb so the dashboard falls back to the text');
update vendor_branches set name_i18n = '{"ar": "جديد", "en": "New"}', address_i18n = '{"ar": "", "en": "New St"}'
 where id = 'fb512000-0000-4000-8000-00000000000a';
select t_assert((select name = 'جديد' and address = 'New St' from vendor_branches
                  where id = 'fb512000-0000-4000-8000-00000000000a'),
  'a jsonb edit rewrites the text, Arabic first');
update vendor_branches set name = 'both', name_i18n = '{"ar": "x", "en": "y"}'
 where id = 'fb512000-0000-4000-8000-00000000000a';
select t_assert((select name_i18n ->> 'ar' = 'x' and name = 'x' from vendor_branches
                  where id = 'fb512000-0000-4000-8000-00000000000a'),
  'when both change, the jsonb wins');

-- the limits are settings
update settings set value = '10' where key = 'branch_prep_time_min';
set role authenticated;
select t_assert(t_ub_044($q$select update_vendor_branch('fb512000-0000-4000-8000-00000000000a',
  '{"ar": "x", "en": "x"}', '{"ar": "", "en": ""}', '{}', 5)$q$) = 'update_branch:invalid_prep_time',
  'the minimum comes from the setting');

-- signed out and anon
select set_config('request.jwt.claims', '{}', false);
select t_assert(t_ub_044($q$select update_vendor_branch('fb512000-0000-4000-8000-00000000000a',
  '{"ar": "x", "en": "x"}', '{"ar": "", "en": ""}', '{}', 20)$q$) = 'update_branch:not_signed_in', 'a signed-out call is refused');
select t_assert(not has_function_privilege('anon', 'update_vendor_branch(uuid, jsonb, jsonb, text[], int)', 'execute'),
  'anon cannot call it');
select t_assert(has_function_privilege('authenticated', 'update_vendor_branch(uuid, jsonb, jsonb, text[], int)', 'execute'),
  'a signed-in session can');
reset role;
drop table ub_result;
drop function t_ub_044(text);
-- the settings this file changes go back to the shipped values: the suite
-- is one transaction, so a value left behind is a value the next file reads
reset role;
select set_config('request.jwt.claims', '', true);
update settings set value = '5'::jsonb where key = 'branch_prep_time_min';
rollback;
