#!/usr/bin/env bash
# Scratch database only. Prerequisites: all migrations applied and
# supabase/tests/000_assert_helper.sql applied, which defines t_assert.
# Restore the old writers, settle an override order, apply 0105, and compare
# every historical ledger/settlement field byte for byte. Everything rolls back.
set -euo pipefail
DB_URL="${1:?scratch database URL required}"
OUT="${2:?output directory required}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
sed -n '/^create or replace function record_delivery_ledger(/,$p' \
  "$ROOT/supabase/migrations/0028_discount_split.sql" > "$WORK/old-delivery.sql"
sed -n '/^create or replace function record_refusal_ledger(/,$p' \
  "$ROOT/supabase/migrations/0024_ledger_fee_once.sql" > "$WORK/old-refusal.sql"
psql "$DB_URL" -X -v ON_ERROR_STOP=1 \
  -v old_delivery="$WORK/old-delivery.sql" -v old_refusal="$WORK/old-refusal.sql" \
  -v migration="$ROOT/supabase/migrations/0105_rider_split_from_settings.sql" \
  -v before="$OUT/history-before.jsonl" -v after="$OUT/history-after.jsonl" <<'SQL'
begin;
\i :old_delivery
\i :old_refusal
select set_config('request.jwt.claims', '', true);
insert into auth.users (id) values
 ('10510000-0000-4000-8000-000000000001'),
 ('10510000-0000-4000-8000-000000000002');
insert into users (id, auth_provider) values
 ('10510000-0000-4000-8000-000000000001', 'google'),
 ('10510000-0000-4000-8000-000000000002', 'google');
insert into user_roles (user_id, role, status) values
 ('10510000-0000-4000-8000-000000000001', 'admin', 'approved'),
 ('10510000-0000-4000-8000-000000000002', 'rider', 'approved');
insert into riders (user_id) values ('10510000-0000-4000-8000-000000000002');
insert into vendors (id, type_code, slug, name, status, commission_pct_override)
 values ('10510000-0000-4000-8000-000000000010', 'restaurant', 'history-override',
         '{"en":"History"}', 'active', 15);
insert into orders (id, customer_id, items_total, delivery_fee_total, settings_snapshot)
 values ('10510000-0000-4000-8000-000000000020',
         '10510000-0000-4000-8000-000000000001', 10000, 2500, '{"commission_pct":25}');
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct)
 values ('10510000-0000-4000-8000-000000000021',
         '10510000-0000-4000-8000-000000000020',
         '10510000-0000-4000-8000-000000000010', 'delivery_platform', 10000,
         '10510000-0000-4000-8000-000000000002', 15);
insert into order_events (order_id, part_id, status_code, actor_role) values
 ('10510000-0000-4000-8000-000000000020',
  '10510000-0000-4000-8000-000000000021', 'delivered', 'rider');
select t_assert((select amount = -2125 from ledger_entries
 where order_id = '10510000-0000-4000-8000-000000000020' and entry_type = 'rider_earning'),
 'old writer fixture really earned 21.25 under the vendor override');
select set_config('request.jwt.claims',
 '{"sub":"10510000-0000-4000-8000-000000000001"}', true);
select admin_settle('rider', '10510000-0000-4000-8000-000000000002', 10375, 'history proof');
-- These two parts are still in flight when the migration applies.
insert into orders (id, customer_id, items_total, delivery_fee_total, settings_snapshot)
 select id, '10510000-0000-4000-8000-000000000001', 10000, 2500,
        '{"commission_pct":25}' from unnest(array[
 '10510000-0000-4000-8000-000000000030'::uuid,
 '10510000-0000-4000-8000-000000000040'::uuid]) id;
insert into order_parts (id, order_id, vendor_id, flow_code, items_total, rider_id, commission_pct)
 select id, id, '10510000-0000-4000-8000-000000000010', 'delivery_platform',
        10000, '10510000-0000-4000-8000-000000000002', 15 from unnest(array[
 '10510000-0000-4000-8000-000000000030'::uuid,
 '10510000-0000-4000-8000-000000000040'::uuid]) id;
create temp view history_rows as
 select 'ledger' as kind, le.id::text as id, to_jsonb(le) as row
 from ledger_entries le
 where le.order_id = '10510000-0000-4000-8000-000000000020'
    or (le.account_type = 'rider' and le.account_id = '10510000-0000-4000-8000-000000000002'
        and le.entry_type = 'settlement')
 union all
 select 'settlement', s.id::text, to_jsonb(s) from settlements s
 where s.account_id = '10510000-0000-4000-8000-000000000002';
\t on
\a
\o :before
select row::text from history_rows order by kind, id;
\o
\i :migration
select record_delivery_ledger('10510000-0000-4000-8000-000000000020');
select t_assert(money_balance('rider', '10510000-0000-4000-8000-000000000002') = 0,
 'historical settled balance remains zero');
-- Unledgered old parts switch to their global snapshot on either path.
select set_config('request.jwt.claims', '', true);
insert into order_events (order_id, part_id, status_code, actor_role) values
 ('10510000-0000-4000-8000-000000000030',
  '10510000-0000-4000-8000-000000000030', 'delivered', 'rider');
insert into refusals (part_id, customer_id) values
 ('10510000-0000-4000-8000-000000000040', '10510000-0000-4000-8000-000000000001');
select t_assert((select count(*) = 2 from ledger_entries
 where order_id in ('10510000-0000-4000-8000-000000000030',
                    '10510000-0000-4000-8000-000000000040')
   and entry_type = 'rider_earning' and amount = -1875),
 'both in-flight pre-migration parts use global snapshot, not stored override');
\o :after
select row::text from history_rows order by kind, id;
\o
rollback;
SQL
cmp "$OUT/history-before.jsonl" "$OUT/history-after.jsonl"
sha256sum "$OUT/history-before.jsonl" "$OUT/history-after.jsonl"
echo 'HISTORICAL LEDGER AND SETTLEMENT ARE BYTE-IDENTICAL'
