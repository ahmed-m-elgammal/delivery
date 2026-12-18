#!/usr/bin/env bash
# Prepares the test project for the app flow video, and puts it back afterwards.
#
# What it changes for a take, all in the TEST project and all reversible:
#   - the demo kitchen is renamed to a shop a customer would believe, and the
#     is_test mark (0159) comes off so the customer app lists it (the order e2e
#     seed does the same for its own walk)
#   - rider_self_signup_enabled goes on, because the row that opens the access
#     code screen is the switch (0205)
#   - one access code is minted here, for this take only. Ali's own code is
#     never touched: it has two uses and both are his.
#   - the e2e customer starts with no rider role and no riders row, so the code
#     in the video is what actually turns the account into a rider
#
# Usage: tools/seed_flow_video.sh take | tools/seed_flow_video.sh restore
set -euo pipefail
: "${SUPABASE_PROJECT_REF:?missing}" "${SUPABASE_URL:?missing}" "${SUPABASE_DB_PASSWORD:?missing}"
MODE="${1:-take}"
[ "${CYCLE_TEST_OK:-}" = "yes" ] || { echo "refusing: set CYCLE_TEST_OK=yes, and only for the test project"; exit 1; }
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
url_host="${SUPABASE_URL#*://}"; url_host="${url_host%%/*}"
case "$url_host" in
  "${SUPABASE_PROJECT_REF}.supabase.co"|"${SUPABASE_PROJECT_REF}.supabase.in") ;;
  *) echo "refusing: SUPABASE_URL host (${url_host}) does not belong to project ${SUPABASE_PROJECT_REF}"; exit 1 ;;
esac
CONN="$(source "$SCRIPT_DIR/supabase_conn.sh")"
export PGPASSWORD="$SUPABASE_DB_PASSWORD"

CODE="${FLOW_RIDER_CODE:-}"
CUSTOMER_EMAIL="${E2E_CUSTOMER_EMAIL:-}"
SHOP_EN="${FLOW_SHOP_EN:-Nour Kitchen}"
SHOP_AR="${FLOW_SHOP_AR:-مطبخ النور}"

if [ "$MODE" = "take" ]; then
  : "${CUSTOMER_EMAIL:?the order e2e seed must run first}"
  if [ -z "$CODE" ]; then
    CODE="FLOW$(openssl rand -hex 3 | tr '[:lower:]' '[:upper:]')"
  fi
  psql "$CONN" -v ON_ERROR_STOP=1 -q \
    -v ce="$CUSTOMER_EMAIL" -v code="$CODE" -v shop_en="$SHOP_EN" -v shop_ar="$SHOP_AR" <<'SQL'
begin;
update public.vendors
   set is_test = false,
       name = jsonb_build_object('en', :'shop_en', 'ar', :'shop_ar')
 where slug = 'demo-marketak-kitchen';
update public.settings set value = 'true'::jsonb where key = 'rider_self_signup_enabled';
create temp table take_customer on commit drop as
  select id from public.users where email = :'ce';
delete from public.user_roles where role = 'rider'
  and user_id in (select id from take_customer);
-- the rider row stays and is online, so the code alone is what grants the
-- role: a rider who is approved but not on shift sees no pool
insert into public.riders (user_id, vendor_id, is_online)
  select id, null, true from take_customer
  on conflict (user_id) do update set vendor_id = null, is_online = true;
insert into public.role_codes (code, role, max_uses, expires_at, note)
values (upper(:'code'), 'rider', 5, now() + interval '7 days', 'app flow video')
on conflict (code) do update set revoked_at = null, expires_at = now() + interval '7 days';
commit;
SQL
  echo "code=$CODE" >> "${GITHUB_OUTPUT:-/dev/null}"
  echo "shop_en=$SHOP_EN" >> "${GITHUB_OUTPUT:-/dev/null}"
  echo "shop_ar=$SHOP_AR" >> "${GITHUB_OUTPUT:-/dev/null}"
  {
    echo "FLOW_RIDER_CODE=$CODE"
    echo "FLOW_SHOP_EN=$SHOP_EN"
    echo "FLOW_SHOP_AR=$SHOP_AR"
  } >> "${GITHUB_ENV:-/dev/null}"
  echo "flow video: shop renamed, rider row switch on, one take code minted"
  exit 0
fi

psql "$CONN" -v ON_ERROR_STOP=1 -q <<'SQL'
begin;
update public.vendors
   set name = jsonb_build_object('en', 'Demo Kitchen (test)', 'ar', 'مطبخ تجريبي (اختبار)'),
       is_test = true
 where slug = 'demo-marketak-kitchen';
update public.settings set value = 'false'::jsonb where key = 'rider_self_signup_enabled';
update public.role_codes set revoked_at = now()
 where note = 'app flow video' and revoked_at is null;
commit;
SQL
echo "flow video: shop name, switch and take code put back"
