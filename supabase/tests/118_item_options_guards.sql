-- 0172: the vendor's door refuses the shapes that can never be satisfied, and a
-- set built on choices that have moved since the form was read.
--
-- Before 0172 these four shapes queued a pending row; if approved, the group
-- could never be satisfied and option_selection refused every selection for the
-- item, so the item stopped being orderable.
--
-- Runs as the authenticated role and rolls back. Creates every row it needs.
begin;
do $fn$ begin
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant usage on schema auth to authenticated;
  end if;
  create or replace function auth.uid() returns uuid language sql stable as $body$
    select coalesce(
      nullif(current_setting('request.jwt.claim.sub', true), ''),
      nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid
  $body$;
exception when insufficient_privilege then
  null;
end $fn$;

grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users (id) values
  ('fd300000-0000-4000-8000-000000000002'),  -- vendor owner
  ('fd300000-0000-4000-8000-000000000003');  -- admin
insert into users (id, auth_provider, profile_complete) values
  ('fd300000-0000-4000-8000-000000000002', 'google', true),
  ('fd300000-0000-4000-8000-000000000003', 'google', true);
insert into user_roles (user_id, role, status) values
  ('fd300000-0000-4000-8000-000000000003', 'admin', 'approved');
insert into vendors (id, type_code, slug, name, status, delivery_mode) values
  ('fdb00000-0000-4000-8000-000000000002', 'restaurant', 'options-guard-0172',
   '{"ar": "حارس", "en": "Guard"}', 'active', 'platform_riders');
insert into vendor_branches (id, vendor_id, name, prep_time_min) values
  ('fdb10000-0000-4000-8000-000000000002', 'fdb00000-0000-4000-8000-000000000002', 'main', 20);
insert into vendor_staff (vendor_id, user_id, staff_role) values
  ('fdb00000-0000-4000-8000-000000000002', 'fd300000-0000-4000-8000-000000000002', 'owner');
insert into items (id, vendor_id, name) values
  ('fdc00000-0000-4000-8000-000000000002', 'fdb00000-0000-4000-8000-000000000002',
   '{"ar": "كباب", "en": "Kebab"}');

select set_config('request.jwt.claims', '{"sub":"fd300000-0000-4000-8000-000000000002"}', false);

-- a minimum above the maximum
select t_assert(t_ms($q$select submit_item_options_edit('fdc00000-0000-4000-8000-000000000002',
  '[{"name":{"en":"Extras"},"kind":"extra","min_select":2,"max_select":1,
     "options":[{"name":{"en":"Cheese"},"price":500},{"name":{"en":"Garlic"},"price":300}]}]'::jsonb)$q$)
  = 'submit_item_options_edit:invalid_bounds', 'a minimum above the maximum is refused at the door');

-- a minimum of two on a one-answer group
select t_assert(t_ms($q$select submit_item_options_edit('fdc00000-0000-4000-8000-000000000002',
  '[{"name":{"en":"Bread"},"kind":"choice","min_select":2,"max_select":null,
     "options":[{"name":{"en":"Baladi"},"price":0},{"name":{"en":"Saj"},"price":0}]}]'::jsonb)$q$)
  = 'submit_item_options_edit:invalid_bounds', 'a one-answer group cannot ask for two');

-- a maximum above the number of options
select t_assert(t_ms($q$select submit_item_options_edit('fdc00000-0000-4000-8000-000000000002',
  '[{"name":{"en":"Extras"},"kind":"extra","min_select":0,"max_select":3,
     "options":[{"name":{"en":"Cheese"},"price":500},{"name":{"en":"Garlic"},"price":300}]}]'::jsonb)$q$)
  = 'submit_item_options_edit:invalid_bounds', 'a maximum past the options is refused');

-- a one-answer group that says two answers
select t_assert(t_ms($q$select submit_item_options_edit('fdc00000-0000-4000-8000-000000000002',
  '[{"name":{"en":"Bread"},"kind":"choice","min_select":0,"max_select":2,
     "options":[{"name":{"en":"Baladi"},"price":0},{"name":{"en":"Saj"},"price":0}]}]'::jsonb)$q$)
  = 'submit_item_options_edit:invalid_bounds', 'a one-answer group has a maximum of one');

select t_assert((select count(*) from item_edits
                  where item_id = 'fdc00000-0000-4000-8000-000000000002') = 0,
  'none of the four refusals queued a row');

-- a shape the form allows still queues
select submit_item_options_edit('fdc00000-0000-4000-8000-000000000002',
  '[{"name":{"en":"Bread"},"kind":"choice","min_select":1,"max_select":1,
     "options":[{"name":{"en":"Baladi"},"price":0},{"name":{"en":"Saj"},"price":0}]}]'::jsonb);
select t_assert((select count(*) from item_edits
                  where item_id = 'fdc00000-0000-4000-8000-000000000002' and status = 'pending') = 1,
  'a good set still queues for approval');

-- the item has no live choices yet; a form built from a set it does not have is
-- refused rather than queued over whatever is live
select set_config('request.jwt.claims', '{"sub":"fd300000-0000-4000-8000-000000000003"}', false);
select approve_item_edit((select id from item_edits
                           where item_id = 'fdc00000-0000-4000-8000-000000000002'
                             and status = 'pending' limit 1));
select set_config('request.jwt.claims', '{"sub":"fd300000-0000-4000-8000-000000000002"}', false);
select t_assert(t_ms($q$select submit_item_options_edit('fdc00000-0000-4000-8000-000000000002',
  '[{"name":{"en":"Extras"},"kind":"extra","min_select":0,"max_select":null,
     "options":[{"name":{"en":"Cheese"},"price":500}]}]'::jsonb,
  '[{"name":{"en":"Bread"},"kind":"choice","min_select":0,"max_select":1,
     "options":[{"name":{"en":"Baladi"},"price":0}]}]'::jsonb)$q$)
  = 'submit_item_options_edit:stale',
  'a set built on choices that have moved since is refused, not queued over the live one');

-- the same proposal against what is live now queues
select t_assert((select submit_item_options_edit('fdc00000-0000-4000-8000-000000000002',
  '[{"name":{"en":"Extras"},"kind":"extra","min_select":0,"max_select":null,
     "options":[{"name":{"en":"Cheese"},"price":500}]}]'::jsonb,
  item_option_groups_json('fdc00000-0000-4000-8000-000000000002')) is not null),
  'a set built on the live choices is queued');

-- the writer itself: a row that reached the queue by another route (a replay, a
-- script, an older client) must not land a group nobody can answer either.
-- The queue keeps one pending row per item, so the one the step above left is
-- cleared first: this is about the writer, not about the queue's index.
delete from item_edits where item_id = 'fdc00000-0000-4000-8000-000000000002';
insert into item_edits (vendor_id, item_id, proposed, status) values
  ('fdb00000-0000-4000-8000-000000000002', 'fdc00000-0000-4000-8000-000000000002',
   '{"option_groups":[{"name":{"en":"Sauce"},"kind":"choice","min_select":2,"max_select":null,
     "options":[{"name":{"en":"Hot"},"price":0},{"name":{"en":"Garlic"},"price":0}]}]}', 'pending');
select set_config('request.jwt.claims', '{"sub":"fd300000-0000-4000-8000-000000000003"}', false);
select t_assert(t_ms($q$select approve_item_edit((select id from item_edits
                   where item_id = 'fdc00000-0000-4000-8000-000000000002'
                     and status = 'pending' order by submitted_at desc limit 1))$q$)
  = 'a choice group is one answer, so min_select is at most 1',
  'approval refuses a one-answer group that asks for two, whatever route queued it');
select set_config('request.jwt.claims', '{"sub":"fd300000-0000-4000-8000-000000000002"}', false);

rollback;
