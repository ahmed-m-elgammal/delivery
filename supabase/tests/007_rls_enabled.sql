-- RLS is enabled on every table (task 0.10)
select t_assert(not exists (
  select 1 from pg_tables
   where schemaname = 'public' and not rowsecurity
     and tablename <> 'spatial_ref_sys' -- owned by PostGIS, not ours
  ), 'every table has RLS enabled');
select t_assert((select count(*) from pg_policies where schemaname = 'public') > 0,
  'policies exist');

-- seeded defaults from AGENTS.md rule 5 / rules-v1 section 14
select t_assert(setting_num('extra_vendor_fee_pct') = 25, 'extra vendor fee pct seeded');
select t_assert(setting_num('commission_pct') = 25, 'commission default 25');
select t_assert(setting_num('vendor_alert_min') = 2, 'vendor alert 2 minutes');
select t_assert(setting_num('cancel_window_min') = 5, 'cancel window 5 minutes');
select t_assert(setting_num('refusal_flag_count') = 2, 'refusal flag at 2');
select t_assert(setting_num('refusal_window_days') = 90, 'refusal window 90 days');
select t_assert(setting_text('delivery_fee_mode') = 'flat', 'flat mode is the default');
select t_assert(setting_text('delivery_fee_rounding') = 'down', 'fee rounds down by default');
select t_assert(setting_num('delivery_range_km') is null, 'no range value until Q3');
select t_assert((select count(*) from status_steps where flow_code = 'delivery_platform') >= 9,
  'default delivery steps seeded');
-- the kinds the repo seeds, by code. A plain count would fail on a project that
-- carries a kind added by hand - marketak-test holds rows no migration inserts -
-- and a missing seeded kind is what this line is for. 0341 adds pharmacy, 0342
-- adds home_kitchen.
select t_assert((select count(*) from vendor_types
                  where code in ('restaurant', 'market', 'supermarket', 'store', 'pharmacy', 'home_kitchen')) = 6,
  'the six vendor types the repo seeds are there');
select t_assert((select count(*) from vendor_types) >= 6, 'and none was removed');
