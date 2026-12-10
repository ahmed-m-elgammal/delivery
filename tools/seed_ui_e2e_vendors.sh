#!/usr/bin/env bash
# Six kitchens for the UI end-to-end money legs, on the Supabase TEST project
# only. The order lifecycle needs more than one vendor to reach the multi-vendor
# cart rules and the extra-vendor delivery fee, and the cart limit needs one
# vendor more than the limit allows: max_vendors_per_cart is a choice of 3 or 5
# (setting_rules, 0049), so six covers both.
#
# They are fixtures, not demo data a customer should see: every row is marked
# is_test (0159) and carries {"ui_e2e": true}, so the customer app never lists
# them, and this script can find exactly what it made. They all sit on one point
# (the demo branch's, where the e2e customer's address is), so the vendor gap and
# the distance to the customer are zero and the fee the money spec checks is the
# formula alone, with no distance arithmetic on top of it.
#
# Idempotent: vendors are upserted by slug, and a vendor that already has a menu
# is left alone. `remove` deletes them, but never one an order still points at.
#
# Usage: tools/seed_ui_e2e_vendors.sh [seed|remove]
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
select pg_advisory_xact_lock(hashtext('marketak_migrations'));
delete from item_variants where item_id in (select id from items where attributes @> '{"ui_e2e": true}');
delete from items where attributes @> '{"ui_e2e": true}';
delete from categories where name @> '{"ui_e2e": true}';
delete from vendors v where v.attributes @> '{"ui_e2e": true}'
  and not exists (select 1 from order_parts p where p.vendor_id = v.id);
commit;
SQL
  echo "ui e2e vendors removed"
  exit 0
fi

psql "$CONN" -v ON_ERROR_STOP=1 -v ve="${E2E_VENDOR_EMAIL:-}" -q <<'SQL'
begin;
set local statement_timeout = '25min';
select pg_advisory_xact_lock(hashtext('marketak_migrations'));
set local statement_timeout to default;

do $seed$
declare
  n int;
  v_id uuid;
  b_id uuid;
  c_id uuid;
  i_id uuid;
begin
  for n in 1 .. 6 loop
    insert into vendors (type_code, slug, name, status, supports_pickup, attributes, is_test)
    values ('restaurant', 'ui-e2e-kitchen-' || n,
            jsonb_build_object('en', 'UI E2E Kitchen ' || n || ' (test)',
                               'ar', 'مطبخ اختبار ' || n),
            'active', false, '{"ui_e2e": true}', true)
    on conflict (slug) do update
      set status = 'active', is_test = true, attributes = '{"ui_e2e": true}'
    returning id into v_id;

    insert into vendor_branches (vendor_id, name, address, phones, prep_time_min, location, is_active)
    select v_id, 'Main', 'Test street, Arish', array['01001234567'], 15,
           ST_GeogFromText('SRID=4326;POINT(33.80 31.13)'), true
     where not exists (select 1 from vendor_branches where vendor_id = v_id);
    -- one point for every kitchen: no gap between them and no distance to the
    -- customer's address, so the fee is the formula and nothing else
    update vendor_branches
       set location = ST_GeogFromText('SRID=4326;POINT(33.80 31.13)'),
           address = 'Test street, Arish', is_active = true
     where vendor_id = v_id;
    select id into b_id from vendor_branches where vendor_id = v_id order by created_at, id limit 1;

    delete from branch_hours where branch_id = b_id;
    insert into branch_hours (branch_id, weekday, opens, closes)
    select b_id, w, time '00:00', time '00:00' from generate_series(0, 6) w;

    if not exists (select 1 from categories where vendor_id = v_id) then
      insert into categories (vendor_id, name, sort_order)
      values (v_id, jsonb_build_object('en', 'Menu', 'ar', 'قائمة', 'ui_e2e', true), 1)
      returning id into c_id;

      insert into items (vendor_id, category_id, name, description, sort_order, attributes)
      values (v_id, c_id, jsonb_build_object('en', 'Bread', 'ar', 'عيش'),
              jsonb_build_object('en', 'One loaf', 'ar', 'رغيف'), 1, '{"ui_e2e": true}')
      returning id into i_id;
      insert into item_variants (item_id, label, price, sort_order)
      values (i_id, '{}'::jsonb, 1000, 1);

      insert into items (vendor_id, category_id, name, description, sort_order, attributes)
      values (v_id, c_id, jsonb_build_object('en', 'Cheese', 'ar', 'جبنة'),
              jsonb_build_object('en', 'A piece', 'ar', 'قطعة'), 2, '{"ui_e2e": true}')
      returning id into i_id;
      insert into item_variants (item_id, label, price, sort_order)
      values (i_id, '{}'::jsonb, 2000, 1);
    end if;
  end loop;
end $seed$;

-- the e2e vendor login is a member of every fixture kitchen, so one token can
-- accept and mark ready every part of a multi-vendor cart. The vendor dashboard
-- is a real surface for a single-vendor order (tests/ordering-spine.spec.ts
-- drives it); for a cart of three kitchens the vendor side is walked at the API
-- layer, and this membership is what makes that possible.
insert into public.vendor_staff (vendor_id, user_id, staff_role)
select v.id, u.id, 'owner'
  from public.vendors v
  join public.users u on u.email = :'ve'
 where v.attributes @> '{"ui_e2e": true}'
on conflict (vendor_id, user_id) do nothing;
commit;
SQL
echo "six ui e2e kitchens ready"
