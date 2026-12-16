#!/usr/bin/env bash
# Idempotent seed for the dashboards end-to-end cycle
# (web/scripts/dashboards-cycle.mts) on the Supabase test project: one vendor
# login, one admin login, one customer login, the cycle vendor with one open
# branch, and the customer's delivery address.
#
# Re-runnable: it reuses what exists, resets the three passwords each run, and
# clears only this cycle's own rows (its vendor's menu and pending edits, its
# customer's orders). It never touches another vendor's data, so it can run
# beside the menu cycle test and the SQL suite.
#
# Credentials are made here, masked in the Actions log and exported to the next
# step through $GITHUB_ENV. They are never printed and never stored.
set -euo pipefail
: "${SUPABASE_ACCESS_TOKEN:?missing}" "${SUPABASE_PROJECT_REF:?missing}" \
  "${SUPABASE_URL:?missing}" "${SUPABASE_DB_PASSWORD:?missing}" \
  "${GITHUB_ENV:?run inside GitHub Actions}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
base="${SUPABASE_URL%/}"

# This script creates accounts and resets their passwords with the service-role
# key, so it refuses unless the caller says out loud that this is the test
# project, and refuses when the URL does not belong to the project ref it was
# given.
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
VENDOR_EMAIL="cycle-dash-vendor@marketak.test"
ADMIN_EMAIL="cycle-dash-admin@marketak.test"
CUSTOMER_EMAIL="cycle-dash-customer@marketak.test"
VENDOR_PASSWORD="$(make_password)"; echo "::add-mask::$VENDOR_PASSWORD"
ADMIN_PASSWORD="$(make_password)"; echo "::add-mask::$ADMIN_PASSWORD"
CUSTOMER_PASSWORD="$(make_password)"; echo "::add-mask::$CUSTOMER_PASSWORD"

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
VENDOR_ID="$(ensure_user "$VENDOR_EMAIL" "$VENDOR_PASSWORD")"
ADMIN_ID="$(ensure_user "$ADMIN_EMAIL" "$ADMIN_PASSWORD")"
CUSTOMER_ID="$(ensure_user "$CUSTOMER_EMAIL" "$CUSTOMER_PASSWORD")"
echo "logins ready (vendor, admin, customer)"

CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
# the seed is one transaction, so a retry after a statement timeout (a lock
# held by another session on the shared project) starts from a clean state
. "$SCRIPT_DIR/psql_retry.sh"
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
-- auth_provider only allows google or apple; the test logins are password
-- users, so they borrow 'google' (a test-only stand-in, same as the SQL tests)
insert into public.users (id, auth_provider, display_name, email, phone, profile_complete)
  values (:'vid', 'google', 'Cycle dashboards vendor', :'ve', '01000000021', true),
         (:'aid', 'google', 'Cycle dashboards admin', :'ae', '01000000022', true),
         (:'cid', 'google', 'Cycle dashboards customer', :'ce', '01000000023', true)
  on conflict (id) do update
    set email = excluded.email, profile_complete = true, is_blocked = false, is_flagged = false;
insert into public.user_roles (user_id, role, status, decided_at)
  values (:'vid', 'vendor_staff', 'approved', now()),
         (:'aid', 'admin', 'approved', now()),
         (:'cid', 'customer', 'approved', now())
  on conflict (user_id, role) do update set status = 'approved';
-- Neither the vendor nor the customer fixture may hold an admin role. Something
-- gave every test login an approved admin row on the test project on 5 Dec (the
-- invite smoke and the manual grant both write role rows), and a fixture that is
-- an admin cannot prove a non-admin control: the menu cycle's self-approval step
-- passed through is_admin() for exactly this reason. seed_order_e2e.sh already
-- strips this from its own vendor; these two rows were missed.
delete from public.user_roles
 where user_id in (:'vid', :'cid') and role = 'admin';
-- the cycle vendor: active, platform riders, one branch open all day so
-- place_order accepts an order from it at any hour of the run
insert into public.vendors (type_code, slug, name, status, delivery_mode)
  values ('restaurant', 'dash-cycle-kitchen',
          '{"ar": "مطبخ دورة اللوحات", "en": "Dash Cycle Kitchen"}', 'active', 'platform_riders')
  on conflict (slug) do update set status = 'active', delivery_mode = 'platform_riders';
insert into public.vendor_staff (vendor_id, user_id, staff_role)
  select id, :'vid', 'owner' from public.vendors where slug = 'dash-cycle-kitchen'
  on conflict (vendor_id, user_id) do nothing;
insert into public.vendor_branches (vendor_id, name, prep_time_min, location, is_active)
  select id, 'Main', 20, ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'), true
    from public.vendors v
   where v.slug = 'dash-cycle-kitchen'
     and not exists (select 1 from public.vendor_branches b where b.vendor_id = v.id);
insert into public.branch_hours (branch_id, weekday, opens, closes)
  select b.id, w, '00:00', '00:00'
    from public.vendor_branches b
    join public.vendors v on v.id = b.vendor_id
   cross join generate_series(0, 6) w
   where v.slug = 'dash-cycle-kitchen'
  on conflict do nothing;
insert into public.addresses (user_id, line, phone, location, is_default)
  select :'cid', 'Cycle test street 1', '01000000023',
         ST_GeogFromText('SRID=4326;POINT(34.8 31.1)'), true
   where not exists (select 1 from public.addresses
                      where user_id = :'cid' and deleted_at is null);
-- clean slate for this cycle only: its vendor's menu and pending edits, its
-- customer's orders (the cleanup script removes the order rows themselves)
delete from public.item_edits where vendor_id = (select id from public.vendors where slug = 'dash-cycle-kitchen');
delete from public.items where vendor_id = (select id from public.vendors where slug = 'dash-cycle-kitchen');
delete from public.categories where vendor_id = (select id from public.vendors where slug = 'dash-cycle-kitchen');
-- the money legs add this customer as a rider by email, and Add Rider refuses an
-- account whose rider role was rejected or revoked: money_make_rider raises
-- 'admin_money:use_restore' and the admin is meant to use Restore on the row
-- instead (0185). That is right for a real admin and wrong for a fixture, which
-- has to start from the state the cycle expects rather than from whatever an
-- earlier run or a hand on the dashboard left behind. The reset is the fixture's
-- job, and the guard fails loudly if it did not take, so a money leg can never
-- again report a refusal that looks like a product fault.
delete from public.vendor_riders where rider_id = :'cid';
delete from public.riders where user_id = :'cid';
delete from public.user_roles where user_id = :'cid' and role = 'rider';
select set_config('marketak.dash_rider_id', :'cid', true);
do $guard$
begin
  if exists (select 1 from public.user_roles
              where user_id = current_setting('marketak.dash_rider_id')::uuid
                and role = 'rider') then
    raise exception 'the dashboards customer still holds a rider role: the money legs add it by email and Add Rider would refuse with use_restore';
  end if;
end
$guard$;
commit;
SQL
psql_retry -f "$seed_sql" -v ON_ERROR_STOP=1 -q \
  -v vid="$VENDOR_ID" -v aid="$ADMIN_ID" -v cid="$CUSTOMER_ID" \
  -v ve="$VENDOR_EMAIL" -v ae="$ADMIN_EMAIL" -v ce="$CUSTOMER_EMAIL" "$CONN"
echo "cycle vendor ready: Dash Cycle Kitchen (slug dash-cycle-kitchen), empty menu"

{
  echo "DASH_VENDOR_EMAIL=$VENDOR_EMAIL"
  echo "DASH_VENDOR_PASSWORD=$VENDOR_PASSWORD"
  echo "DASH_ADMIN_EMAIL=$ADMIN_EMAIL"
  echo "DASH_ADMIN_PASSWORD=$ADMIN_PASSWORD"
  echo "DASH_CUSTOMER_EMAIL=$CUSTOMER_EMAIL"
  echo "DASH_CUSTOMER_PASSWORD=$CUSTOMER_PASSWORD"
} >> "$GITHUB_ENV"
