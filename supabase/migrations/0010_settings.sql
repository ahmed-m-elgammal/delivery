-- 0010: settings, per-vendor overrides, history, seeded defaults
-- (schema-v1 section 9, AGENTS.md rule 5, tasks 0.11)
create table settings (
  key text primary key,
  value jsonb,
  description text,
  updated_by uuid references users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger settings_updated_at before update on settings
  for each row execute function set_updated_at();

create table vendor_settings (
  vendor_id uuid not null references vendors (id) on delete cascade,
  key text not null,
  value jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (vendor_id, key)
);
create trigger vendor_settings_updated_at before update on vendor_settings
  for each row execute function set_updated_at();

create table settings_history (
  id bigserial primary key,
  key text not null,
  old_value jsonb,
  new_value jsonb,
  changed_by uuid,
  at timestamptz not null default now()
);
create trigger settings_history_append_only
  before update or delete on settings_history
  for each row execute function block_append_only();

-- record every settings change in the history
create or replace function log_settings_change() returns trigger
language plpgsql as $$
begin
  insert into settings_history (key, old_value, new_value, changed_by)
  values (coalesce(old.key, new.key), old.value, new.value, new.updated_by);
  return coalesce(old, new);
end;
$$;
create trigger settings_log after insert or update on settings
  for each row execute function log_settings_change();

-- seeded defaults (rules-v1 section 14 and schema-v1 section 9)
insert into settings (key, value, description) values
  ('multi_vendor_cart_enabled', 'true',  'Allow carts with several vendors'),
  ('max_vendors_per_cart', '3',          'Maximum vendors in one cart (3 or 5)'),
  ('extra_vendor_fee_pct', '25',         'Added-vendor fee step, percent of the base fee'),
  ('fee_formula', '"additive"',          'Multi-vendor fee formula: additive or compounding'),
  ('commission_pct', '25',               'Platform commission percent of the delivery fee (20 to 30)'),
  ('delivery_fee_mode', '"flat"',        'Delivery fee mode: flat or per_distance'),
  ('base_delivery_fee', '2500',          'Base delivery fee in piasters (25.00 EGP)'),
  ('per_km_rate', '500',                 'Per-km rate in piasters for per-distance mode'),
  ('vendor_gap_km', '1',                 'Vendor-to-vendor free gap in km before per-km charge'),
  ('delivery_fee_rounding', '"down"',    'Delivery fee rounding: down or up'),
  ('distance_factor', '1.3',             'Straight-line distance multiplier'),
  ('out_of_range_rule', '"per_distance"','Out-of-range rule: per_distance or double'),
  ('out_of_range_per_km_rate', null,     'Per-km rate beyond range; null means per_km_rate'),
  ('delivery_range_km', null,            'Normal delivery range in km; null until Ali sets it (Q3 deferred)'),
  ('unavailable_item_cancel_min', '3',   'Minutes before an unavailable item is cancelled'),
  ('vendor_alert_min', '2',              'Minutes before the vendor missed-order alert'),
  ('vendor_alert_repeat_min', '2',       'Minutes between repeats of the vendor alert'),
  ('refusal_flag_count', '2',            'Refusals inside the window that flag a customer'),
  ('refusal_window_days', '90',          'Rolling refusal counting window in days'),
  ('cancel_window_min', '5',             'Customer free cancel window in minutes'),
  ('scheduled_min_lead_min', '60',       'Earliest scheduled time, minutes from now'),
  ('scheduled_dispatch_lead_min', '30',  'Riders see a scheduled order this many minutes before'),
  ('scheduled_free_cancel_before_min', '60', 'Free cancel until this many minutes before the slot'),
  ('scheduled_vendor_release_min', '60', 'Vendor alert clock starts this many minutes before the slot'),
  ('pickup_hold_min', '60',              'Minutes after ready before a pickup no-show is marked'),
  ('pickup_multi_vendor_enabled', 'false', 'Allow pickup in multi-vendor carts'),
  ('rider_location_interval_s', null,    'Rider location send interval; set after the map test'),
  ('eta_speed_kmh', '25',                'Speed used for the delivery time estimate'),
  ('popular_window_days', '30',          'Window for the popular-vendors ranking'),
  ('help_whatsapp_number', null,         'WhatsApp number behind the Help button');

-- typed readers used by server functions
create or replace function setting_num(p_key text) returns numeric
language sql stable as $$
  select (value #>> '{}')::numeric from settings where key = p_key
$$;

create or replace function setting_bool(p_key text) returns boolean
language sql stable as $$
  select (value #>> '{}')::boolean from settings where key = p_key
$$;

create or replace function setting_text(p_key text) returns text
language sql stable as $$
  select value #>> '{}' from settings where key = p_key
$$;
