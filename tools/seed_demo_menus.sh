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

if [ "${1:-seed}" = "remove" ]; then
  psql "$CONN" -v ON_ERROR_STOP=1 -q <<'SQL'
begin;
delete from item_variants where item_id in (select id from items where attributes @> '{"demo": true}');
delete from items where attributes @> '{"demo": true}';
delete from categories where id in (select id from categories where name @> '{"demo": true}');
commit;
SQL
  echo "demo menus removed"
  exit 0
fi

psql "$CONN" -v ON_ERROR_STOP=1 -q <<'SQL'
begin;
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
