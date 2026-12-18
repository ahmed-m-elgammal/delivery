#!/usr/bin/env bash
# Idempotent seed for the menu approval cycle test on the Supabase test
# project: a vendor login, an admin login, a Pizza Corner test vendor linked to
# the vendor login. Re-runnable: it reuses what exists, resets the two test
# passwords each run, and clears only the test vendor's menu rows so every run
# starts from an empty menu.
#
# The vendor is marked is_test (0159) so it never reaches a customer: it was the
# one fixture on the project without the mark, and it listed as a second "Pizza
# Corner" beside the real one on the app's home list.
#
# Credentials are made here, masked in the Actions log and exported to the
# next step through $GITHUB_ENV. They are never printed and never stored.
#
# That last word is load-bearing: the two passwords are regenerated on every
# run, so a copy saved anywhere else is stale the next time any of the three
# workflows that call this script runs - cycle-test.yml on its 00:00 UTC
# schedule, role-smoke.yml, and menu-photos-proof.yml.
#
# admin-invite-smoke.yml is not one of them, though its header used to say it
# was: it runs no seed step and makes its own admin and probe accounts, so it
# never resets these logins. It is named here because the next reader will check
# that file and find it looking like a fourth caller.
#
# Do not sign in as cycle-admin@marketak.test by hand from a stored password;
# it will be rejected and the rejection looks like a wrong account rather than
# an expired one. Manual checks use a real admin login, and the nightlies seed
# their own.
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
VENDOR_EMAIL="cycle-vendor@marketak.test"
ADMIN_EMAIL="cycle-admin@marketak.test"
VENDOR_PASSWORD="$(make_password)"; echo "::add-mask::$VENDOR_PASSWORD"
ADMIN_PASSWORD="$(make_password)"; echo "::add-mask::$ADMIN_PASSWORD"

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
echo "logins ready (vendor and admin)"

export PGPASSWORD="${SUPABASE_DB_PASSWORD:?missing}"
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"
psql "$CONN" -v ON_ERROR_STOP=1 -q -v vid="$VENDOR_ID" -v aid="$ADMIN_ID" -v ve="$VENDOR_EMAIL" -v ae="$ADMIN_EMAIL" <<'SQL'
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
insert into public.users (id, auth_provider, display_name, email)
  values (:'vid', 'google', 'Cycle test vendor', :'ve'),
         (:'aid', 'google', 'Cycle test admin', :'ae')
  on conflict (id) do update set email = excluded.email;
insert into public.user_roles (user_id, role, status, decided_at)
  values (:'vid', 'vendor_staff', 'approved', now()), (:'aid', 'admin', 'approved', now())
  on conflict (user_id, role) do update set status = 'approved';
-- is_test (0159), like the six UI e2e kitchens: this is a fixture, and the
-- customer app's list is catalog_vendor_cards, which skips a test vendor. The
-- cycle itself reads the vendor row through RLS, which is_test does not touch,
-- so the vendor is still reachable to this script's own customer-side reads.
insert into public.vendors (type_code, slug, name, status, is_test)
  values ('restaurant', 'pizza-corner-cycle-test', '{"ar": "بيتزا كورنر", "en": "Pizza Corner"}', 'active', true)
  on conflict (slug) do update set status = 'active', is_test = true;
insert into public.vendor_staff (vendor_id, user_id, staff_role)
  select id, :'vid', 'owner' from public.vendors where slug = 'pizza-corner-cycle-test'
  on conflict (vendor_id, user_id) do nothing;
-- The fixture vendor must not hold an admin role. Step 5 asks a session that is
-- not an admin to approve a menu edit and expects a refusal; asked of this
-- account it approved the row instead, because cycle-vendor@marketak.test has
-- held an approved admin role on the test project since 5 Dec. The step now
-- asks a minted guest, but the fixture stays wrong while the role is there: any
-- future step that asks this vendor for a refusal would pass through is_admin().
delete from public.user_roles
 where user_id = :'vid' and role = 'admin';
-- Fail loudly rather than quietly repairing if something grants it again in the
-- same run: a fixture that is an admin cannot prove a vendor control.
select set_config('marketak.cycle_vendor_id', :'vid', true);
do $guard$
begin
  if exists (select 1 from public.user_roles
              where user_id = current_setting('marketak.cycle_vendor_id')::uuid
                and role = 'admin') then
    raise exception 'the cycle vendor still holds an admin role: a vendor control asked of this account would pass through is_admin()';
  end if;
end
$guard$;
-- the vendor dashboard reads vendor_staff -> vendors -> an active branch, so the
-- test vendor needs one (created once, reused after)
insert into public.vendor_branches (vendor_id, name)
  select id, 'Cycle test branch' from public.vendors
  where slug = 'pizza-corner-cycle-test'
    and not exists (select 1 from public.vendor_branches b where b.vendor_id = vendors.id);
-- clean slate for this test vendor only (items cascade to variants)
delete from public.item_edits where vendor_id = (select id from public.vendors where slug = 'pizza-corner-cycle-test');
delete from public.items where vendor_id = (select id from public.vendors where slug = 'pizza-corner-cycle-test');
delete from public.categories where vendor_id = (select id from public.vendors where slug = 'pizza-corner-cycle-test');
commit;
SQL
echo "test vendor ready: Pizza Corner (slug pizza-corner-cycle-test), empty menu"
{
  echo "CYCLE_VENDOR_EMAIL=$VENDOR_EMAIL"
  echo "CYCLE_VENDOR_PASSWORD=$VENDOR_PASSWORD"
  echo "CYCLE_ADMIN_EMAIL=$ADMIN_EMAIL"
  echo "CYCLE_ADMIN_PASSWORD=$ADMIN_PASSWORD"
} >> "$GITHUB_ENV"
