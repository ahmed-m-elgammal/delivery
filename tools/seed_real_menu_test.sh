#!/usr/bin/env bash
# The real menus Ali sent on 4 Dec 2026 on the TEST project, so he can try the
# app end to end with content that came from printed menus, not demo rows.
#
# What it writes: four active vendors in four parts of Cairo, each with a
# branch, opening hours, its categories and its printed EGP prices. Rokna Cafe
# is the deep one (8 categories, 70 items); Pizza Corner, Crepe Corner and
# T.E.B.Y come from their own menus. Plus Ali's own login as customer + admin +
# owner of Rokna, and four orders in the states the vendor and admin boards
# render (placed, preparing, ready, delivered).
#
# No item has a photo: the menus he sent carry no image references and the repo
# has none, so image_key stays null for all of them.
#
# Idempotent: every row has a deterministic id, so a second run updates the
# same rows instead of duplicating the menu. The orders are only inserted when
# they are missing.
#
# Reading the counts this prints: "no users row for that address or phone" means
# the seed ran before the account existed, not that the account is not his.
# create_user_shell only makes the users row on the first sign-in, so a seed
# that runs first sees nothing. Pass his user id (ALI_USER_ID) once it is known
# and the grant matches on the id instead of guessing.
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
# Whose account the roles go to. No defaults on purpose: a seed script that
# defaults to one person's address, phone and user id is a script nobody else
# can run, and the next person to run it either seeds against him without
# meaning to or fails for a reason the message does not explain. Set
# ALI_EMAIL and ALI_PHONE as repository variables; the run stops here if
# either is missing.
: "${ALI_EMAIL:?ALI_EMAIL is not set - add a repository variable ALI_EMAIL with the address of the account the roles go to}"
: "${ALI_PHONE:?ALI_PHONE is not set - add a repository variable ALI_PHONE with the phone number in the profile of that account}"
# The account the app is signed into. Optional: when it is empty the grant
# matches on the address or phone only, which is what a seed that runs before
# the first sign-in has to do.
ALI_USER_ID="${ALI_USER_ID:-}"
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

# 1. The menu files, in this order and no other. Each one is under the 350-line
#    cap (AGENTS.md rule 4), which is why one vendor's menu is several files.
#    The list is written out rather than globbed: a glob sorts by name, and a
#    name sort is not a dependency order.
#
#    Rokna first because it is the vendor the seeded orders use, then the other
#    three, then the roles. The roles go last on purpose: the owner rows name
#    all four vendors, and a roles file that runs before the vendors exist
#    would leave three of them without an owner.
SEED_FILES="
real_menu_rokna_part1.sql
real_menu_rokna_part2.sql
real_menu_rokna_part3.sql
real_menu_vendor_pizza_corner_part1.sql
real_menu_vendor_pizza_corner_part2.sql
real_menu_vendor_crepe_corner_part1.sql
real_menu_vendor_crepe_corner_part2.sql
real_menu_vendor_teby.sql
real_menu_roles.sql
"
#
# The whole seed is ONE transaction, and it opens with the migrations lock, so
# the run queues in the database and not only in the runner. The files carry
# their own begin;/commit; because they were split to stay under the 350-line
# cap (AGENTS.md rule 4), and the split is what added those pairs; the stream
# strips them again, the same way run_db_tests_supabase.sh strips them from the
# test files. A failure halfway now leaves nothing behind instead of a
# half-seeded project, and every file is idempotent, so the next run picks up
# where this one stopped.
#
# The lock: one seed at a time on the shared project, the database's own queue,
# deeper than the runner's. The `marketak-test` concurrency group in ci.yml
# serialises the jobs we control, but GitHub keeps one pending run per group and
# drops the older pending one, which then needs a hand re-run having run no step
# at all. This is the same key apply_migrations_supabase.sh and
# run_db_tests_supabase.sh take, so a seed waits for a running apply or suite
# and they wait for it. Transaction-scoped: the commit below releases it, and so
# does a dropped connection. Waiting is allowed to be long (the job's own
# timeout still ends it), so the statement timeout is raised around the lock and
# put back before the seed's own work runs.
{
  echo "begin;"
  echo "set local statement_timeout = '25min';"
  echo "select pg_advisory_xact_lock(hashtext('marketak_migrations'));"
  echo "set local statement_timeout to default;"
  for f in $SEED_FILES; do
    printf '\\echo == seed %s\n' "$f"
    sed '/^begin;$/d; /^commit;$/d' "$SCRIPT_DIR/../supabase/seed/$f"
  done
  # 2. the orders, once, when there is a customer to own them
  if [ -n "$cust" ]; then
    printf '\\echo == seed %s\n' real_menu_orders.sql
    sed '/^begin;$/d; /^commit;$/d' "$SCRIPT_DIR/../supabase/seed/real_menu_orders.sql"
  fi
  # 2b. the demo rows the older seed leaves behind, so the list is the real menus
  printf '\\echo == seed %s\n' demo_rows_cleanup.sql
  sed '/^begin;$/d; /^commit;$/d' "$SCRIPT_DIR/../supabase/seed/demo_rows_cleanup.sql"
  # 4. optional: walk the demo vendor's half of Ali's live order, then take the
  #    unstaffed demo vendor out of the orderable set (WALK_DEMO_PART=yes)
  if [ "${WALK_DEMO_PART:-no}" = "yes" ]; then
    printf '\\echo == seed %s\n' ops_demo_order_walk.sql
    cat "$SCRIPT_DIR/../supabase/seed/ops_demo_order_walk.sql"
  fi
  echo "commit;"
} | psql "$CONN" -v ON_ERROR_STOP=1 -q --no-psqlrc \
      -v ali="$ALI_EMAIL" -v ali_phone="$ALI_PHONE" -v ali_user_id="$ALI_USER_ID" \
      -v cust="$cust"

if [ -n "$cust" ]; then
  echo "orders seeded for customer $CUSTOMER_EMAIL"
else
  echo "orders not seeded: no customer login"
fi

# 3. what is there now, so the run says what it did
psql "$CONN" -tA --no-psqlrc -v ali="$ALI_EMAIL" -v ali_phone="$ALI_PHONE" <<'SQL'
select 'vendor: ' || (v.name ->> 'en') || ' (' || v.slug || ', ' || v.status || ') | branch: '
       || coalesce((select b.address || ' @ ' || round(st_y(b.location::geometry)::numeric, 4)
                      || ',' || round(st_x(b.location::geometry)::numeric, 4)
                      from vendor_branches b where b.vendor_id = v.id and b.is_active limit 1), 'none')
       || ' | categories: ' || (select count(*) from categories c where c.vendor_id = v.id)
       || ' | items: ' || (select count(*) from items i where i.vendor_id = v.id and i.deleted_at is null)
       || ' | variants: ' || (select count(*) from item_variants iv join items i on i.id = iv.item_id
                              where i.vendor_id = v.id)
       || ' | items with a photo: ' || (select count(*) from items i where i.vendor_id = v.id
                                       and i.image_key is not null)
  from vendors v
 where v.slug in ('rokna-cafe', 'pizza-corner', 'crepe-corner', 'teby')
 order by v.slug;
select 'total vendors seeded: ' || count(*) from vendors
 where slug in ('rokna-cafe', 'pizza-corner', 'crepe-corner', 'teby');
select 'total items: ' || count(*) || ', total variants: ' ||
       (select count(*) from item_variants iv join items i on i.id = iv.item_id
         join vendors v2 on v2.id = i.vendor_id
        where v2.slug in ('rokna-cafe', 'pizza-corner', 'crepe-corner', 'teby'))
  from items i join vendors v on v.id = i.vendor_id
 where v.slug in ('rokna-cafe', 'pizza-corner', 'crepe-corner', 'teby');
select 'orders on rokna: ' || count(distinct o.id) || ' (' ||
       coalesce(string_agg(distinct p.status_code, ', '), 'none') || ')'
  from orders o join order_parts p on p.order_id = o.id
  join vendors v on v.id = p.vendor_id where v.slug = 'rokna-cafe';
select 'ali login: ' || coalesce((select u.id::text from users u
         where lower(btrim(u.email)) = lower(:'ali')
            or (:'ali_phone' <> '' and regexp_replace(coalesce(u.phone, ''), '[^0-9]', '', 'g')
                = regexp_replace(:'ali_phone', '[^0-9]', '', 'g'))),
       'no users row for that address or phone');
select 'ali roles: ' || coalesce((select string_agg(r.role || '=' || r.status, ', ')
         from user_roles r join users u on u.id = r.user_id
        where lower(btrim(u.email)) = lower(:'ali')
           or (:'ali_phone' <> '' and regexp_replace(coalesce(u.phone, ''), '[^0-9]', '', 'g')
               = regexp_replace(:'ali_phone', '[^0-9]', '', 'g'))), 'none');
select 'owner of the seeded vendors: ' || coalesce((select string_agg(v.slug, ', ' order by v.slug)
         from vendor_staff s join users u on u.id = s.user_id join vendors v on v.id = s.vendor_id
        where v.slug in ('rokna-cafe', 'pizza-corner', 'crepe-corner', 'teby')
          and s.staff_role = 'owner'), 'none');
-- who has signed in at all, without printing anyone's address into a public log
select 'logins on this project: ' || count(*) from auth.users;
select 'google sign-ins: ' || count(*) from auth.users u
 where to_jsonb(u) -> 'raw_app_meta_data' ->> 'provider' = 'google';
select 'address domains seen: ' || coalesce(string_agg(distinct split_part(lower(email), '@', 2), ', '), 'none')
  from auth.users where email is not null;
select 'exact match for the guessed address: ' || count(*) from auth.users
 where lower(email) = lower(:'ali');
select 'accounts created in the last hour: ' || count(*) from auth.users
 where created_at > now() - interval '1 hour';
select 'vendor-side owner account: ' || coalesce((select string_agg(distinct
         regexp_replace(u.email, '^(.).*@(.*)$', '\1***@\2'), ', ')
         from vendor_staff s join users u on u.id = s.user_id
         join vendors v on v.id = s.vendor_id
        where v.slug in ('rokna-cafe', 'pizza-corner', 'crepe-corner', 'teby')
          and s.staff_role = 'owner'), 'none');
select 'signed-in accounts (masked, created, provider, roles): ' || coalesce((
         select string_agg(regexp_replace(u.email, '^(..).*@(.*)$', '\1***@\2')
                || ' ' || x.created_at::date || ' ' || u.auth_provider
                || ' [' || coalesce((select string_agg(r.role, ',' order by r.role)
                                       from user_roles r where r.user_id = u.id), 'none') || ']',
                ' | ' order by x.created_at)
         from users u join auth.users x on x.id = u.id
        where u.auth_provider = 'google' or lower(u.email) like '%@marketak.test'), 'none');
select 'admin roles now on: ' || coalesce((select string_agg(regexp_replace(u.email, '^(.).*@(.*)$', '\1***@\2'), ', ')
         from user_roles r join users u on u.id = r.user_id where r.role = 'admin'), 'none');
SQL

# 5. optional: read the order's events, notifications and pg_net answers
if [ "${DIAG_ORDER:-no}" = "yes" ]; then
  psql "$CONN" -v ON_ERROR_STOP=0 --no-psqlrc \
    -f "$SCRIPT_DIR/../supabase/seed/ops_order_diagnose.sql"
fi
