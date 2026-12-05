#!/usr/bin/env bash
# The real Rokna Cafe menu on the TEST project, so Ali can try the app end to
# end with content that came from a printed menu he sent (4 Dec 2026), not
# demo rows.
#
# What it writes: one active vendor (rokna-cafe) with a Cairo branch, its
# opening hours, 8 categories, 70 items with their sizes, Ali's own login as
# customer + admin + owner of that vendor, and four orders in the states the
# vendor and admin boards render (placed, preparing, ready, delivered).
#
# Idempotent: every row has a deterministic id, so a second run updates the
# same rows instead of duplicating the menu. The orders are only inserted when
# they are missing.
#
# TEST PROJECT ONLY, like tools/seed_cycle_test.sh: it creates a login, so it
# refuses unless the caller says out loud that this is the test project and the
# URL belongs to the project ref it was given.
set -euo pipefail
: "${SUPABASE_PROJECT_REF:?missing}" "${SUPABASE_URL:?missing}" "${SUPABASE_DB_PASSWORD:?missing}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
base="${SUPABASE_URL%/}"
[ "${CYCLE_TEST_OK:-}" = "yes" ] || {
  echo "refusing to seed: set CYCLE_TEST_OK=yes, and only for the test project"
  exit 1
}
url_host="${base#*://}"
url_host="${url_host%%/*}"
case "$url_host" in
  "${SUPABASE_PROJECT_REF}.supabase.co"|"${SUPABASE_PROJECT_REF}.supabase.in") ;;
  *)
    echo "refusing to seed: SUPABASE_URL host (${url_host}) does not belong to project ${SUPABASE_PROJECT_REF}"
    exit 1
    ;;
esac
echo "seeding the real menu into the test project ${SUPABASE_PROJECT_REF} (${url_host})"

# The orders need a customer. A login made here (not a real person) owns them;
# it is created once and reused. Without the access token the menu and Ali's
# roles still go in and the orders are skipped with a line saying so.
ALI_EMAIL="${ALI_EMAIL:-ahmedmelgammal6@gmail.com}"
CUSTOMER_EMAIL="seed-customer@marketak.test"
cust=""
if [ -n "${SUPABASE_ACCESS_TOKEN:-}" ]; then
  service_key="$(curl -fsS --max-time 30 -H "Authorization: Bearer ${SUPABASE_ACCESS_TOKEN}" \
    "https://api.supabase.com/v1/projects/${SUPABASE_PROJECT_REF}/api-keys?reveal=true" \
    | jq -r '[.[] | select(.name == "service_role")][0].api_key // empty')"
  if [ -n "$service_key" ]; then
    echo "::add-mask::$service_key"
    cust="$(curl -fsS --max-time 30 -H "apikey: $service_key" -H "Authorization: Bearer $service_key" \
      "$base/auth/v1/admin/users?per_page=1000" \
      | jq -r --arg e "$CUSTOMER_EMAIL" '[.users[] | select(.email == $e)][0].id // empty')"
    if [ -z "$cust" ]; then
      cust="$(curl -fsS --max-time 30 -X POST -H "apikey: $service_key" -H "Authorization: Bearer $service_key" \
        -H "Content-Type: application/json" "$base/auth/v1/admin/users" \
        -d "$(jq -n --arg e "$CUSTOMER_EMAIL" --arg p "$(openssl rand -base64 24 | tr -d '/+=' | cut -c1-24)" \
             '{email: $e, password: $p, email_confirm: true}')" | jq -r '.id')"
    fi
  else
    echo "no service_role key read with the access token; the orders are skipped"
  fi
else
  echo "SUPABASE_ACCESS_TOKEN is not set here; the orders are skipped"
fi

export PGPASSWORD="$SUPABASE_DB_PASSWORD"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"

# 1. the vendor, its branch, its hours, the menu, and Ali's roles
psql "$CONN" -v ON_ERROR_STOP=1 -q --no-psqlrc -v ali="$ALI_EMAIL" \
  -f "$SCRIPT_DIR/../supabase/seed/real_menu_test.sql"

# 2. the orders, once, when there is a customer to own them
if [ -n "$cust" ]; then
  psql "$CONN" -v ON_ERROR_STOP=1 -q --no-psqlrc -v cust="$cust" \
    -f "$SCRIPT_DIR/../supabase/seed/real_menu_orders.sql"
  echo "orders seeded for customer $CUSTOMER_EMAIL"
else
  echo "orders not seeded: no customer login"
fi

# 3. what is there now, so the run says what it did
psql "$CONN" -tA --no-psqlrc -v ali="$ALI_EMAIL" <<'SQL'
select 'vendor: ' || v.name ->> 'en' || ' (' || v.slug || ', ' || v.status || ')'
  from vendors v where v.slug = 'rokna-cafe';
select 'branch: ' || b.address from vendor_branches b join vendors v on v.id = b.vendor_id
 where v.slug = 'rokna-cafe';
select 'categories: ' || count(*) from categories c join vendors v on v.id = c.vendor_id
 where v.slug = 'rokna-cafe';
select 'items: ' || count(*) || ', variants: ' || (select count(*) from item_variants iv
         join items i on i.id = iv.item_id join vendors v2 on v2.id = i.vendor_id
        where v2.slug = 'rokna-cafe')
  from items i join vendors v on v.id = i.vendor_id where v.slug = 'rokna-cafe';
select 'items with a photo: ' || count(*) from items i join vendors v on v.id = i.vendor_id
 where v.slug = 'rokna-cafe' and i.image_key is not null;
select 'orders on this vendor: ' || count(distinct o.id) || ' (' ||
       coalesce(string_agg(distinct p.status_code, ', '), 'none') || ')'
  from orders o join order_parts p on p.order_id = o.id
  join vendors v on v.id = p.vendor_id where v.slug = 'rokna-cafe';
select 'ali login: ' || coalesce((select u.id::text from users u
         where lower(btrim(u.email)) = lower(:'ali')), 'MISSING - sign in with Google once, then run this again');
select 'ali roles: ' || coalesce((select string_agg(r.role || '=' || r.status, ', ')
         from user_roles r join users u on u.id = r.user_id
        where lower(btrim(u.email)) = lower(:'ali')), 'none');
select 'ali owns the vendor: ' || coalesce((select 'yes' from vendor_staff s join users u on u.id = s.user_id
         join vendors v on v.id = s.vendor_id
        where v.slug = 'rokna-cafe' and lower(btrim(u.email)) = lower(:'ali') limit 1), 'no');
SQL
