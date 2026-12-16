#!/usr/bin/env bash
# Seed for the order end to end test (web/scripts/order-e2e.mjs) on the
# Supabase TEST project: a customer, a vendor, an admin and a platform rider
# login, the customer's
# default address at the demo vendor's branch, the demo vendor's owner link, the
# E2E10 promo, and the flat delivery fee the totals assume. Run
# tools/seed_demo_menus.sh first: it makes the open-all-day demo vendor, its
# branch and its menu. Re-runnable: it reuses what exists, resets the four
# passwords each run, and clears the customer's earlier orders first, so a run
# that died before its own cleanup cannot leave residue behind. The fee settings
# it pins are remembered for tools/cleanup_order_e2e.sh, which puts them back.
#
# Credentials are made here, masked in the Actions log and exported to the
# next step through $GITHUB_ENV. They are never printed and never stored.
# The service-role key is fetched with the access token for this job only and
# stays on the runner; it never goes into the browser bundle.
set -euo pipefail
: "${SUPABASE_ACCESS_TOKEN:?missing}" "${SUPABASE_PROJECT_REF:?missing}" "${SUPABASE_URL:?missing}" "${GITHUB_ENV:?run inside GitHub Actions}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
base="${SUPABASE_URL%/}"

# This script creates accounts and resets their passwords with the service-role
# key, unlike the migration step which only applies DDL. Point it at the real
# project by accident and it would write real users there, so it refuses unless
# the caller says out loud that this is the test project, and it refuses when
# the URL does not belong to the project ref it was given.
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
echo "seeding the test project ${SUPABASE_PROJECT_REF} (${url_host})"

service_key="$(curl -fsS --max-time 30 -H "Authorization: Bearer ${SUPABASE_ACCESS_TOKEN}" \
  "https://api.supabase.com/v1/projects/${SUPABASE_PROJECT_REF}/api-keys?reveal=true" \
  | jq -r '[.[] | select(.name == "service_role")][0].api_key // empty')"
[ -n "$service_key" ] || { echo "could not read the service key for the seed"; exit 1; }
echo "::add-mask::$service_key"

make_password() { openssl rand -base64 24 | tr -d '/+=' | cut -c1-24; }
CUSTOMER_EMAIL="e2e-customer@marketak.test"
VENDOR_EMAIL="e2e-vendor@marketak.test"
ADMIN_EMAIL="e2e-admin@marketak.test"
# the rider the money leg drives: a platform rider (vendor_id null) who is
# online, so admin_assign_rider accepts him
RIDER_EMAIL="e2e-rider@marketak.test"
CUSTOMER_PASSWORD="$(make_password)"; echo "::add-mask::$CUSTOMER_PASSWORD"
VENDOR_PASSWORD="$(make_password)"; echo "::add-mask::$VENDOR_PASSWORD"
ADMIN_PASSWORD="$(make_password)"; echo "::add-mask::$ADMIN_PASSWORD"
RIDER_PASSWORD="$(make_password)"; echo "::add-mask::$RIDER_PASSWORD"

# create the login, or reset its password and confirm it when it already exists
ensure_user() {
  local email="$1" password="$2" id
  id="$(curl -fsS --max-time 30 -H "apikey: $service_key" -H "Authorization: Bearer $service_key" \
    "$base/auth/v1/admin/users?per_page=1000" | jq -r --arg e "$email" '[.users[] | select(.email == $e)][0].id // empty')"
  if [ -n "$id" ]; then
    curl -fsS --max-time 30 -o /dev/null -X PUT -H "apikey: $service_key" -H "Authorization: Bearer $service_key" \
      -H "Content-Type: application/json" "$base/auth/v1/admin/users/$id" \
      -d "$(jq -n --arg p "$password" '{password: $p, email_confirm: true}')"
  else
    id="$(curl -fsS --max-time 30 -X POST -H "apikey: $service_key" -H "Authorization: Bearer $service_key" \
      -H "Content-Type: application/json" "$base/auth/v1/admin/users" \
      -d "$(jq -n --arg e "$email" --arg p "$password" '{email: $e, password: $p, email_confirm: true}')" | jq -r '.id')"
  fi
  [ -n "$id" ] && [ "$id" != "null" ] || { echo "could not create or find $email"; exit 1; }
  printf '%s' "$id"
}
CUSTOMER_ID="$(ensure_user "$CUSTOMER_EMAIL" "$CUSTOMER_PASSWORD")"
VENDOR_ID="$(ensure_user "$VENDOR_EMAIL" "$VENDOR_PASSWORD")"
ADMIN_ID="$(ensure_user "$ADMIN_EMAIL" "$ADMIN_PASSWORD")"
RIDER_ID="$(ensure_user "$RIDER_EMAIL" "$RIDER_PASSWORD")"
echo "logins ready (customer, vendor, admin and rider)"

export PGPASSWORD="${SUPABASE_DB_PASSWORD:?missing}"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"

# the fee settings are pinned below so the fee the cart shows is the fee the
# server charges; read what the project has now so the cleanup can put it back
. "$SCRIPT_DIR/psql_retry.sh"
prev_fee_mode="$(psql_retry "$CONN" -tA -c "select coalesce(value::text, '') from public.settings where key = 'delivery_fee_mode'")"
prev_base_fee="$(psql_retry "$CONN" -tA -c "select coalesce(value::text, '') from public.settings where key = 'base_delivery_fee'")"

# Start from a known state, not just a legal one. A run that died before its own
# cleanup leaves the e2e customer's orders behind, and the e2e's assertions count
# that customer's orders: run 47528765429 failed on exactly that residue (a stale
# order still pointed at the address this seed replaces, and the FK refused the
# delete). tools/cleanup_order_e2e.sh already knows how to remove every dependent
# row with the append-only triggers handled, so it is called here rather than
# duplicating that SQL in a second place. Its fee restore is a no-op at this
# point: E2E_PREV_* are only written at the end of this script.
"$SCRIPT_DIR/cleanup_order_e2e.sh"

# the seed is one transaction, so a retry after a statement timeout (a lock
# held by another session on the shared project) starts from a clean state
seed_sql="$(mktemp)"
trap 'rm -f "$seed_sql"' EXIT
cat > "$seed_sql" <<'SQL'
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
do $check$
begin
  if not exists (select 1 from public.vendors where slug = 'demo-marketak-kitchen') then
    raise exception 'run tools/seed_demo_menus.sh first: the demo vendor does not exist';
  end if;
end $check$;
-- the demo vendor is test data, so a customer never sees it (0159). This walk is
-- the customer flow, so the mark comes off for the run and
-- tools/cleanup_order_e2e.sh puts it back.
update public.vendors set is_test = false where slug = 'demo-marketak-kitchen';
-- auth_provider only allows google or apple; the test logins are password
-- users, so they borrow 'google' (a test-only stand-in, same as the SQL tests)
insert into public.users (id, auth_provider, display_name, email, phone, profile_complete)
  values (:'cid', 'google', 'E2E customer', :'ce', '01000000099', true),
         (:'vid', 'google', 'E2E vendor', :'ve', null, false),
         (:'aid', 'google', 'E2E admin', :'ae', null, false),
         (:'rid', 'google', 'E2E rider', :'re', '01000000098', true)
  on conflict (id) do update set email = excluded.email,
    profile_complete = excluded.profile_complete, phone = excluded.phone;
insert into public.user_roles (user_id, role, status, decided_at)
  values (:'vid', 'vendor_staff', 'approved', now()), (:'aid', 'admin', 'approved', now()),
         (:'rid', 'rider', 'approved', now())
  on conflict (user_id, role) do update set status = 'approved';
-- The vendor login is a vendor and nothing else. Something gave this account an
-- approved admin row on the test project (the invite smoke and the manual grant
-- both write role rows), and the dashboard sends a login that holds admin to
-- /admin/ instead of the vendor board. The board specs then drove the wrong
-- screen while their URL check still passed, because /admin/ ends in a slash too.
-- The row is removed here rather than worked around in the specs: a vendor login
-- that is also an admin is a fixture that lies about what it is testing.
delete from public.user_roles where user_id = :'vid' and role <> 'vendor_staff';
-- the same rule for the two fixtures that are not the admin: the customer and
-- the rider hold no admin row either. Both did on the test project (5 Dec), and
-- a customer login that is an admin quietly widens every check asked of it.
delete from public.user_roles where user_id in (:'cid', :'rid') and role = 'admin';
-- a platform rider: no vendor, online, so admin_assign_rider takes him (0053)
insert into public.riders (user_id, vendor_id, is_online)
  values (:'rid', null, true)
  on conflict (user_id) do update set vendor_id = null, is_online = true;
insert into public.vendor_staff (vendor_id, user_id, staff_role)
  select id, :'vid', 'owner' from public.vendors where slug = 'demo-marketak-kitchen'
  on conflict (vendor_id, user_id) do nothing;
-- the customer's default address sits at the demo branch (Arish). The row is
-- updated in place instead of deleted: orders from an earlier run can still point
-- at it, orders.address_id does not cascade, and that FK is what refused the
-- delete in run 47528765429. Address rows no order references are still removed,
-- so a re-run does not accumulate them, and the defaults are cleared before one
-- row is set, which keeps the one-default index from 0037 satisfied.
delete from public.addresses a
 where a.user_id = :'cid'
   and not exists (select 1 from public.orders o where o.address_id = a.id);
update public.addresses set is_default = false
 where user_id = :'cid' and is_default and deleted_at is null;
update public.addresses set line = 'Test street 1, Arish', phone = '01000000099',
       location = ST_GeogFromText('SRID=4326;POINT(33.80 31.13)'),
       is_default = true, deleted_at = null
 where id = (select a.id from public.addresses a
              where a.user_id = :'cid'
              order by a.created_at desc, a.id
              limit 1);
insert into public.addresses (user_id, line, phone, location, is_default)
  select :'cid', 'Test street 1, Arish', '01000000099',
         ST_GeogFromText('SRID=4326;POINT(33.80 31.13)'), true
 where not exists (select 1 from public.addresses where user_id = :'cid');
-- totals in the test are exact only in flat mode (same as supabase/tests/028)
update public.settings set value = '"flat"' where key = 'delivery_fee_mode';
update public.settings set value = '2500' where key = 'base_delivery_fee';
-- E2E10: 10% on products, platform funded, reusable so a re-run is not refused
insert into public.promos (code, source, applies_to, discount_type, value, starts_at,
                           expires_at, reuse_mode, status, funded_by)
  values ('E2E10', 'platform', 'products', 'percent', 10, now() - interval '1 day',
          now() + interval '1 day', 'reusable_until_expiry', 'active', 'platform')
  on conflict (upper(code)) do update set status = 'active', value = 10,
    starts_at = excluded.starts_at, expires_at = excluded.expires_at,
    reuse_mode = excluded.reuse_mode;
commit;
SQL
psql_retry -f "$seed_sql" -v ON_ERROR_STOP=1 -q -v cid="$CUSTOMER_ID" -v vid="$VENDOR_ID" -v aid="$ADMIN_ID" \
  -v rid="$RIDER_ID" -v ce="$CUSTOMER_EMAIL" -v ve="$VENDOR_EMAIL" -v ae="$ADMIN_EMAIL" \
  -v re="$RIDER_EMAIL" "$CONN"
echo "order e2e fixtures ready"
{
  echo "E2E_CUSTOMER_EMAIL=$CUSTOMER_EMAIL"
  echo "E2E_CUSTOMER_PASSWORD=$CUSTOMER_PASSWORD"
  echo "E2E_VENDOR_EMAIL=$VENDOR_EMAIL"
  echo "E2E_VENDOR_PASSWORD=$VENDOR_PASSWORD"
  echo "E2E_ADMIN_EMAIL=$ADMIN_EMAIL"
  echo "E2E_ADMIN_PASSWORD=$ADMIN_PASSWORD"
  echo "E2E_RIDER_EMAIL=$RIDER_EMAIL"
  echo "E2E_RIDER_PASSWORD=$RIDER_PASSWORD"
  echo "E2E_PREV_FEE_MODE=$prev_fee_mode"
  echo "E2E_PREV_BASE_FEE=$prev_base_fee"
} >> "$GITHUB_ENV"
