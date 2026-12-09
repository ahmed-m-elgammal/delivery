#!/usr/bin/env bash
# Demo menus for the Supabase TEST project, so the customer app can be tried
# end to end (browse, cart, checkout, tracking). Test project only.
#
# Gives every active vendor that has no categories yet two categories with
# three items each, plain names in English and Arabic, prices in integer
# piasters. Vendors that already have a menu are left alone, and so are the
# cycle test vendors (their data is removed by their own cleanup). Items are
# tagged attributes {"demo": true}, so `tools/seed_demo_menus.sh remove`
# deletes exactly what this script made.
#
# It always makes sure one demo vendor exists ("Demo Kitchen (test)", slug
# demo-marketak-kitchen, with a branch and opening hours), upserted by slug so a
# project that already holds other vendors still gets it; `remove` deletes it
# too unless it has orders. That vendor is marked is_test (0159), so a customer
# never sees it on the home list or in dish search; the order e2e clears the
# mark for its own walk and puts it back.
#
# Usage: tools/seed_demo_menus.sh [seed|remove]
set -euo pipefail
: "${SUPABASE_PROJECT_REF:?missing}" "${SUPABASE_URL:?missing}" "${SUPABASE_DB_PASSWORD:?missing}"
[ "${CYCLE_TEST_OK:-}" = "yes" ] || {
  echo "refusing to act: set CYCLE_TEST_OK=yes, and only for the test project"
  exit 1
}
base="${SUPABASE_URL%/}"
url_host="${base#*://}"
url_host="${url_host%%/*}"
case "$url_host" in
  "${SUPABASE_PROJECT_REF}.supabase.co"|"${SUPABASE_PROJECT_REF}.supabase.in") ;;
  *)
    echo "refusing to act: SUPABASE_URL host (${url_host}) does not belong to project ${SUPABASE_PROJECT_REF}"
    exit 1
    ;;
esac
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"

case "${1:-seed}" in
  seed|remove) ;;
  *)
    echo "refusing: unknown action '${1}' (expected seed or remove)" >&2
    exit 2
    ;;
esac

if [ "${1:-seed}" = "remove" ]; then
  psql "$CONN" -v ON_ERROR_STOP=1 -q <<'SQL'
begin;
-- One seed at a time on the shared project: this is the database's own queue,
-- deeper than the runner's. The `marketak-test` concurrency group in ci.yml
-- serialises the jobs we control, but GitHub keeps one pending run per group
-- and drops the older pending one, which then needs a hand re-run having run no
-- step at all. This is the same lock key apply_migrations_supabase.sh and
-- run_db_tests_supabase.sh take, so a seed waits for a running apply or suite
-- and they wait for it. Transaction-scoped: the commit below releases it, and
-- so does a dropped connection. Waiting is allowed to be long (the job's own
-- timeout still ends it), so the statement timeout is raised around the lock
-- and put back before the seed's own work runs.
set local statement_timeout = '25min';
select pg_advisory_xact_lock(hashtext('marketak_migrations'));
set local statement_timeout to default;
delete from item_variants where item_id in (select id from items where attributes @> '{"demo": true}');
delete from items where attributes @> '{"demo": true}';
delete from categories where id in (select id from categories where name @> '{"demo": true}');
delete from vendors where slug = 'demo-marketak-kitchen'
  and not exists (select 1 from order_parts p where p.vendor_id = vendors.id);
commit;
SQL
  echo "demo menus removed"
  exit 0
fi

psql "$CONN" -v ON_ERROR_STOP=1 -q -v suspend="${DEMO_SUSPEND_CYCLE_VENDORS:-yes}" <<'SQL'
begin;
-- One seed at a time on the shared project: this is the database's own queue,
-- deeper than the runner's. The `marketak-test` concurrency group in ci.yml
-- serialises the jobs we control, but GitHub keeps one pending run per group
-- and drops the older pending one, which then needs a hand re-run having run no
-- step at all. This is the same lock key apply_migrations_supabase.sh and
-- run_db_tests_supabase.sh take, so a seed waits for a running apply or suite
-- and they wait for it. Transaction-scoped: the commit below releases it, and
-- so does a dropped connection. Waiting is allowed to be long (the job's own
-- timeout still ends it), so the statement timeout is raised around the lock
-- and put back before the seed's own work runs.
set local statement_timeout = '25min';
select pg_advisory_xact_lock(hashtext('marketak_migrations'));
set local statement_timeout to default;
-- the switch below is read inside the do block, where psql does not
-- substitute variables, so it is set on the connection first
select set_config('demo.suspend_cycle_vendors', :'suspend', true);
-- category names carry a demo flag so remove can find them
create temp table demo_menu (cat int, cat_en text, cat_ar text, item_en text,
  item_ar text, desc_en text, desc_ar text, price bigint, pos int);
insert into demo_menu values
  (1, 'Mains', 'الأطباق الرئيسية', 'Grilled chicken', 'فراخ مشوية', 'Half a chicken with rice', 'نصف فرخة مع أرز', 18500, 1),
  (1, 'Mains', 'الأطباق الرئيسية', 'Beef kofta', 'كفتة', 'Four pieces with salad', 'أربع قطع مع سلطة', 16000, 2),
  (1, 'Mains', 'الأطباق الرئيسية', 'Koshary', 'كشري', 'Rice, lentils and tomato sauce', 'أرز وعدس وصلصة طماطم', 6000, 3),
  (2, 'Drinks and sides', 'مشروبات وإضافات', 'Fresh orange juice', 'عصير برتقال', 'A large cup', 'كوب كبير', 4500, 1),
  (2, 'Drinks and sides', 'مشروبات وإضافات', 'French fries', 'بطاطس', 'A medium portion', 'حصة وسط', 3500, 2),
  (2, 'Drinks and sides', 'مشروبات وإضافات', 'Water', 'مياه', 'A small bottle', 'زجاجة صغيرة', 1000, 3);

do $seed$
declare
  v record;
  m record;
  d record;
  c_id uuid;
  i_id uuid;
begin
  -- leftovers of the cycle tests must not show in the customer app; their own
  -- seeds switch them back on when a cycle runs. Only when the caller asks: a
  -- run sharing the project with a cycle must not switch its vendor off under
  -- it (the order e2e workflow passes DEMO_SUSPEND_CYCLE_VENDORS=no).
  if coalesce(current_setting('demo.suspend_cycle_vendors', true), 'yes') = 'yes' then
    update vendors set status = 'suspended'
     where slug in ('pizza-corner-cycle-test', 'dash-cycle-kitchen') and status = 'active';
  end if;
  -- the order e2e needs this vendor by slug, so it is upserted by slug: a
  -- project that already has other active vendors (the demo-data ones) still
  -- gets it, and an existing row is only brought back to active. The old guard
  -- asked whether the project had any active non-cycle vendor at all, which is
  -- a different question, and skipped this block on a project that had one.
  -- It is marked is_test (0159), so no customer ever sees it: catalog_vendor_cards
  -- and search_dishes skip a test vendor. The order e2e clears the mark for the
  -- length of its own walk and puts it back (tools/seed_order_e2e.sh, cleanup).
  insert into vendors (type_code, slug, name, status, supports_pickup, attributes, is_test)
  values ('restaurant', 'demo-marketak-kitchen',
          '{"en": "Demo Kitchen (test)", "ar": "مطبخ تجريبي (اختبار)"}', 'active', true,
          '{"demo": true}', true)
  on conflict (slug) do update set status = 'active', is_test = true;
  insert into vendor_branches (vendor_id, name, address, phones, prep_time_min, location, is_active)
  select id, 'Main', 'Test street, Arish', array['01001234567'], 20,
         ST_GeogFromText('SRID=4326;POINT(33.80 31.13)'), true
    from vendors where slug = 'demo-marketak-kitchen'
     and not exists (select 1 from vendor_branches b where b.vendor_id = vendors.id);
  -- the branch sits in Arish, where the app serves, also when an earlier run put it in Cairo
  update vendor_branches b set address = 'Test street, Arish',
         location = ST_GeogFromText('SRID=4326;POINT(33.80 31.13)')
    from vendors vd where vd.id = b.vendor_id and vd.slug = 'demo-marketak-kitchen';
  -- the demo vendor is open around the clock, so a test order never meets a
  -- closed kitchen (closes = opens means the window runs to the next midnight)
  delete from branch_hours where branch_id in (
    select b.id from vendor_branches b join vendors vd on vd.id = b.vendor_id
     where vd.slug = 'demo-marketak-kitchen');
  insert into branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, time '00:00', time '00:00'
    from vendor_branches b join vendors vd on vd.id = b.vendor_id, generate_series(0, 6) w
   where vd.slug = 'demo-marketak-kitchen';
  for v in
    select vd.id from vendors vd
     where vd.status = 'active' and vd.slug not like '%cycle%'
       and not exists (select 1 from categories c where c.vendor_id = vd.id)
  loop
    for m in select distinct cat, cat_en, cat_ar from demo_menu order by cat loop
      insert into categories (vendor_id, name, sort_order)
      values (v.id, jsonb_build_object('en', m.cat_en, 'ar', m.cat_ar, 'demo', true), m.cat)
      returning id into c_id;
      for d in select * from demo_menu x where x.cat = m.cat order by x.pos loop
        insert into items (vendor_id, category_id, name, description, sort_order, attributes)
        values (v.id, c_id, jsonb_build_object('en', d.item_en, 'ar', d.item_ar),
                jsonb_build_object('en', d.desc_en, 'ar', d.desc_ar), d.pos,
                '{"demo": true}')
        returning id into i_id;
        insert into item_variants (item_id, label, price, sort_order)
        values (i_id, '{}'::jsonb, d.price, 1);
      end loop;
    end loop;
  end loop;
end $seed$;
commit;
SQL
echo "demo menus seeded"
