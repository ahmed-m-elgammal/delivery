#!/usr/bin/env bash
# Prepares the test project for the app flow video, and puts it back afterwards.
#
# What it changes for a take, all in the TEST project and all reversible:
#   - the shop on camera is a REAL vendor from the project, not the demo
#     kitchen. A made-up name in a video that goes to App Review reads as a
#     mockup, which is the opposite of what the submission needs. The pick is
#     made from the data: a real vendor with a logo and the most items that can
#     go in the basket in one tap (no variants, no option groups), because the
#     take taps the row's add button and nothing else.
#   - the demo kitchen goes back behind is_test so it is not on the home beside
#     the real shops.
#   - the shop's oldest active branch (the one place_order picks) is moved next
#     to the customer's pin, with the customer's street and a readable phone,
#     so the shop page does not say Cairo and the tracking estimate is a short
#     trip instead of hundreds of minutes. The old address, phones and location
#     are put back exactly in restore.
#   - the e2e vendor login is added to the shop's staff for the take, so the
#     rider half accepts and readies the order through the dashboard's own RPC.
#     The row is deleted in restore only if this script added it.
#   - the "test" promo popup is switched off for the take, so it cannot land on
#     the home while the camera is rolling. Switched back on afterwards.
#   - rider_self_signup_enabled goes on, because the row that opens the access
#     code screen is the switch (0205)
#   - one access code is minted here, for this take only. Ali's own code is
#     never touched: it has two uses and both are his.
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
VENDOR_EMAIL="${E2E_VENDOR_EMAIL:-}"

if [ "$MODE" = "take" ]; then
  : "${CUSTOMER_EMAIL:?the order e2e seed must run first}"
  : "${VENDOR_EMAIL:?the order e2e seed must run first}"
  if [ -z "$CODE" ]; then
    CODE="FLOW$(openssl rand -hex 3 | tr '[:lower:]' '[:upper:]')"
  fi

  # ---- the shop on camera ------------------------------------------------
  # A real vendor, chosen from the project's own data. "simple" counts the
  # items a customer can put in the basket with one tap on the row: available,
  # not sold by weight, with no variants and no option groups. The branch is
  # the vendor's oldest active one, the same rule place_order uses.
  PICK=$(psql "$CONN" -t -A -F'|' -v ON_ERROR_STOP=1 <<'SQL'
with simple as (
  select i.vendor_id, count(*) as n
    from public.items i
   where i.deleted_at is null
     and i.is_available
     and not i.sold_by_weight
     and not exists (select 1 from public.item_variants v
                      where v.item_id = i.id and v.is_available)
     and not exists (select 1 from public.item_option_groups g
                      where g.item_id = i.id)
   group by 1
)
select v.slug,
       v.name ->> 'en',
       coalesce(v.name ->> 'ar', v.name ->> 'en'),
       coalesce(s.n, 0),
       v.id::text,
       coalesce(b.id::text, ''),
       coalesce(b.address, ''),
       coalesce(b.phones::text, ''),
       coalesce(st_astext(b.location::geometry), '')
  from public.vendors v
  left join simple s on s.vendor_id = v.id
  left join lateral (
    select * from public.vendor_branches vb
     where vb.vendor_id = v.id and vb.is_active
     order by vb.created_at, vb.id
     limit 1
  ) b on true
 where v.status = 'active'
   and not v.is_test
   and v.slug <> 'demo-marketak-kitchen'
   and v.slug in ('rokna-cafe', 'crepe-corner', 'teby', 'pizza-corner')
 order by (v.logo_key is not null) desc, coalesce(s.n, 0) desc
 limit 1;
SQL
)
  [ -n "$PICK" ] || { echo "refusing: no real vendor to film"; exit 1; }
  IFS='|' read -r SHOP_SLUG SHOP_EN SHOP_AR SHOP_SIMPLE SHOP_VENDOR_ID \
    BRANCH_ID OLD_ADDR OLD_PHONES OLD_LOC <<< "$PICK"
  echo "shop on camera: $SHOP_EN ($SHOP_SLUG), $SHOP_SIMPLE one-tap items"
  [ -n "$BRANCH_ID" ] || { echo "refusing: $SHOP_SLUG has no active branch"; exit 1; }

  VENDOR_USER_ID=$(psql "$CONN" -t -A -v ON_ERROR_STOP=1 -v ve="$VENDOR_EMAIL" <<'SQL'
select u.id::text from public.users u
 where u.email = :'ve' and u.deleted_at is null
 order by u.created_at, u.id
 limit 1;
SQL
)
  [ -n "$VENDOR_USER_ID" ] || { echo "refusing: no live user for $VENDOR_EMAIL"; exit 1; }
  STAFF_ADDED=$(psql "$CONN" -t -A -v ON_ERROR_STOP=1 \
    -v vid="$SHOP_VENDOR_ID" -v uid="$VENDOR_USER_ID" <<'SQL'
select case when exists (
  select 1 from public.vendor_staff
   where vendor_id = :'vid'::uuid and user_id = :'uid'::uuid
) then '0' else '1' end;
SQL
)
  echo "filming branch: $BRANCH_ID, e2e vendor staff row to add: $STAFF_ADDED"

  psql "$CONN" -v ON_ERROR_STOP=1 -q \
    -v ce="$CUSTOMER_EMAIL" -v code="$CODE" -v slug="$SHOP_SLUG" \
    -v branch="$BRANCH_ID" -v shop_vendor="$SHOP_VENDOR_ID" \
    -v vendor_uid="$VENDOR_USER_ID" <<'SQL'
begin;
-- the test kitchens must not sit on the home beside the real shops
update public.vendors set is_test = true
 where slug in ('demo-marketak-kitchen', 'dash-cycle-kitchen');
-- the shop on camera must be visible and open
update public.vendors set is_test = false where slug = :'slug';
-- nothing that says "test" on screen: the customer's address is what the home
-- header and checkout read, and the shop's branch is what its page shows
update public.addresses
   set line = 'El Geish Street 12, Arish', phone = '01023456789'
 where id = (select a.id from public.addresses a
               join public.users u on u.id = a.user_id
              where u.email = :'ce'
              order by a.is_default desc, a.created_at desc
              limit 1);
update public.vendor_branches
   set address = 'El Geish Street 12, Arish',
       phones = '{01023456789}'::text[],
       location = ST_GeogFromText('SRID=4326;POINT(33.806 31.1325)')
 where id = :'branch'::uuid;
-- the "test" promo popup is fetched after the home draws and would land on it
-- mid-take; off for the take, back on in restore
update public.offer_popups
   set is_active = false
 where is_active
   and (promo_code = 'ABC2026'
        or lower(coalesce(title ->> 'en', '')) = 'test'
        or lower(coalesce(title ->> 'ar', '')) = 'test');
update public.settings set value = 'true'::jsonb where key = 'rider_self_signup_enabled';
create temp table take_customer on commit drop as
  select id from public.users where email = :'ce';
delete from public.user_roles where role = 'rider'
  and user_id in (select id from take_customer);
-- An open shift left from an earlier run would make the take say "on shift
-- since" that old time, and the seed's own is_online=true is reset by the
-- approved-role trigger anyway. Close it and keep the rider row offline, so
-- the code is what grants the role and the rider starts a fresh shift on
-- camera.
update public.shifts
   set ended_at = now()
 where rider_id in (select id from take_customer)
   and ended_at is null;
insert into public.riders (user_id, vendor_id, is_online, current_shift_id)
  select id, null, false, null from take_customer
  on conflict (user_id) do update
    set vendor_id = null, is_online = false, current_shift_id = null;
insert into public.role_codes (code, role, max_uses, expires_at, note)
values (upper(:'code'), 'rider', 5, now() + interval '7 days', 'app flow video')
on conflict (code) do update set revoked_at = null, expires_at = now() + interval '7 days';
insert into public.vendor_staff (vendor_id, user_id, staff_role)
values (:'shop_vendor'::uuid, :'vendor_uid'::uuid, 'owner')
on conflict (vendor_id, user_id) do nothing;
commit;
SQL
  echo "code=$CODE" >> "${GITHUB_OUTPUT:-/dev/null}"
  echo "shop_en=$SHOP_EN" >> "${GITHUB_OUTPUT:-/dev/null}"
  echo "shop_ar=$SHOP_AR" >> "${GITHUB_OUTPUT:-/dev/null}"
  {
    echo "FLOW_RIDER_CODE=$CODE"
    echo "FLOW_SHOP_EN=$SHOP_EN"
    echo "FLOW_SHOP_AR=$SHOP_AR"
    echo "FLOW_SHOP_SLUG=$SHOP_SLUG"
    echo "FLOW_BRANCH_ID=$BRANCH_ID"
    echo "FLOW_BRANCH_OLD_ADDRESS=$OLD_ADDR"
    echo "FLOW_BRANCH_OLD_PHONES=$OLD_PHONES"
    echo "FLOW_BRANCH_OLD_LOCATION=$OLD_LOC"
    echo "FLOW_VENDOR_STAFF_ADDED=$STAFF_ADDED"
    echo "FLOW_STAFF_VENDOR_ID=$SHOP_VENDOR_ID"
    echo "FLOW_STAFF_USER_ID=$VENDOR_USER_ID"
  } >> "${GITHUB_ENV:-/dev/null}"
  echo "flow video: $SHOP_EN on camera, branch pinned near the customer, e2e vendor on staff, demo kitchen hidden, promo popup off, one take code minted"
  exit 0
fi

psql "$CONN" -v ON_ERROR_STOP=1 -q <<'SQL'
begin;
update public.vendors
   set name = jsonb_build_object('en', 'Demo Kitchen (test)', 'ar', 'مطبخ تجريبي (اختبار)'),
       is_test = true
 where slug = 'demo-marketak-kitchen';
update public.offer_popups
   set is_active = true
 where promo_code = 'ABC2026' or lower(coalesce(title ->> 'en', '')) = 'test';
update public.vendors set is_test = false where slug = 'dash-cycle-kitchen';
update public.addresses
   set line = 'Test street 1, Arish', phone = '01000000099'
 where line = 'El Geish Street 12, Arish';
update public.vendor_branches
   set address = 'Test street, Arish', phones = '{01001234567}'
 where address = 'El Geish Street 12, Arish';
update public.settings set value = 'false'::jsonb where key = 'rider_self_signup_enabled';
update public.role_codes set revoked_at = now()
 where note = 'app flow video' and revoked_at is null;
commit;
SQL
if [ -n "${FLOW_BRANCH_ID:-}" ]; then
  psql "$CONN" -v ON_ERROR_STOP=1 -q \
    -v branch="$FLOW_BRANCH_ID" \
    -v addr="${FLOW_BRANCH_OLD_ADDRESS:-}" \
    -v phones="${FLOW_BRANCH_OLD_PHONES:-}" \
    -v loc="${FLOW_BRANCH_OLD_LOCATION:-}" <<'SQL'
begin;
update public.vendor_branches
   set address = nullif(:'addr', ''),
       phones = case when :'phones' = '' then '{}'::text[]
                     else :'phones'::text[] end,
       location = case when :'loc' = '' then null
                       else ST_GeogFromText('SRID=4326;' || :'loc') end
 where id = :'branch'::uuid;
commit;
SQL
fi
if [ "${FLOW_VENDOR_STAFF_ADDED:-0}" = "1" ] &&
   [ -n "${FLOW_STAFF_VENDOR_ID:-}" ] &&
   [ -n "${FLOW_STAFF_USER_ID:-}" ]; then
  psql "$CONN" -v ON_ERROR_STOP=1 -q \
    -v shop_vendor="$FLOW_STAFF_VENDOR_ID" \
    -v vendor_uid="$FLOW_STAFF_USER_ID" <<'SQL'
begin;
delete from public.vendor_staff
 where vendor_id = :'shop_vendor'::uuid and user_id = :'vendor_uid'::uuid;
commit;
SQL
fi
echo "flow video: demo kitchen, promo popup, take code, filming branch and staff row put back"
