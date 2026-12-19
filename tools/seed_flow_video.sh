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

if [ "$MODE" = "take" ]; then
  : "${CUSTOMER_EMAIL:?the order e2e seed must run first}"
  if [ -z "$CODE" ]; then
    CODE="FLOW$(openssl rand -hex 3 | tr '[:lower:]' '[:upper:]')"
  fi

  # ---- the shop on camera ------------------------------------------------
  # A real vendor, chosen from the project's own data. "simple" counts the
  # items a customer can put in the basket with one tap on the row: available,
  # not sold by weight, with no variants and no option groups.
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
       coalesce(s.n, 0)
  from public.vendors v
  left join simple s on s.vendor_id = v.id
 where v.status = 'active'
   and not v.is_test
   and v.slug <> 'demo-marketak-kitchen'
   and v.slug in ('rokna-cafe', 'crepe-corner', 'teby', 'pizza-corner')
 order by (v.logo_key is not null) desc, coalesce(s.n, 0) desc
 limit 1;
SQL
)
  [ -n "$PICK" ] || { echo "refusing: no real vendor to film"; exit 1; }
  IFS='|' read -r SHOP_SLUG SHOP_EN SHOP_AR SHOP_SIMPLE <<< "$PICK"
  echo "shop on camera: $SHOP_EN ($SHOP_SLUG), $SHOP_SIMPLE one-tap items"

  psql "$CONN" -v ON_ERROR_STOP=1 -q \
    -v ce="$CUSTOMER_EMAIL" -v code="$CODE" -v slug="$SHOP_SLUG" <<'SQL'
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
update public.vendor_branches b
   set address = 'El Geish Street 12, Arish', phones = '{01023456789}'
 where b.vendor_id = (select v.id from public.vendors v where v.slug = :'slug')
   and (b.address ilike 'Test street%' or '01001234567' = any(b.phones));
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
    echo "FLOW_SHOP_SLUG=$SHOP_SLUG"
  } >> "${GITHUB_ENV:-/dev/null}"
  echo "flow video: $SHOP_EN on camera, demo kitchen hidden, promo popup off, one take code minted"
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
echo "flow video: demo kitchen, promo popup and take code put back"
