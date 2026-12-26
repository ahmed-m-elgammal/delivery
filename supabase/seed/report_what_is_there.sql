-- Read-only: what the test project already carries before anything else is
-- seeded. Run by the seed demo menus workflow's `report` action; writes nothing.
\echo '== the four real vendors'
select v.slug,
       v.status,
       (v.name ->> 'en') as name_en,
       (v.logo_key is not null) as has_logo,
       (v.cover_key is not null) as has_cover,
       count(i.id) filter (where i.deleted_at is null) as items,
       count(i.id) filter (where i.deleted_at is null and i.image_key is not null) as items_with_photo,
       count(i.id) filter (where i.deleted_at is null and i.created_at > now() - interval '2 days') as items_added_2d
from vendors v
left join items i on i.vendor_id = v.id
where v.slug in ('rokna-cafe', 'pizza-corner', 'crepe-corner', 'teby')
group by v.slug, v.name, v.logo_key, v.cover_key, v.status
order by v.slug;

\echo '== every vendor: menu size and recency'
select v.slug,
       v.status,
       (v.logo_key is not null) as has_logo,
       (v.cover_key is not null) as has_cover,
       (select count(*) from categories c where c.vendor_id = v.id) as categories,
       (select count(*) from items i where i.vendor_id = v.id and i.deleted_at is null) as items,
       (select count(*) from items i where i.vendor_id = v.id and i.deleted_at is null and i.image_key is not null) as with_photo,
       (select count(*) from items i where i.vendor_id = v.id and i.deleted_at is null and i.created_at > now() - interval '2 days') as added_2d
from vendors v
order by v.status, v.slug;

\echo '== devices: who has a phone registered for pushes'
select u.id,
       u.phone,
       u.email,
       count(dt.id) as tokens,
       max(dt.last_seen_at) as last_seen,
       string_agg(dt.platform, ',' order by dt.platform) as platforms
from users u
left join device_tokens dt on dt.user_id = u.id
group by u.id, u.phone, u.email
order by count(dt.id) desc, max(dt.last_seen_at) desc nulls last
limit 25;

\echo '== recent notifications and whether they were delivered'
select n.id, n.user_id, n.type, n.delivery_state, n.created_at, n.sent_at
from notifications n
order by n.created_at desc
limit 10;

\echo '== library import runs: the SQL suite asserts this table is empty'
select r.id, r.source_file, r.started_at, r.finished_at,
       r.products_added, r.products_updated, r.note
from library_import_runs r
order by r.started_at desc
limit 10;

\echo '== vendor_offers: is RLS on, and which policies answer'
select c.relrowsecurity as rls_on, c.relforcerowsecurity as forced
from pg_class c where c.oid = 'public.vendor_offers'::regclass;
select p.polname, p.polcmd,
       pg_get_expr(p.polqual, p.polrelid) as using_expr,
       p.polroles::regrole[] as roles
from pg_policy p where p.polrelid = 'public.vendor_offers'::regclass;
