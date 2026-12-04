-- 0049: the admin Settings screen writes settings (tasks 3.10, 3.12).
--
-- settings has had a read policy since 0017 and no write path: no insert or
-- update policy, and the history trigger from 0010 records whatever lands in
-- the table. This migration adds the one door in. A client never updates
-- settings directly, because a bad value (a negative fee, 9 vendors in a cart,
-- "flat" spelled "Flat") is read by place_order and calc_delivery_fee on the
-- next order, and nothing downstream re-checks it.
--
-- setting_rules says what each key may hold. It is data, not code in the
-- function, so a later migration that adds a setting adds one row here and the
-- screen and the server agree on the same bounds (web/tests/adminSettings.test.ts
-- fails if a key in the screen has no rule here).
--
-- update_settings(changes) takes a json object of key -> value, checks every
-- pair before it writes any, and writes them in one transaction, so one card
-- on the screen saves whole or not at all. A value equal to the saved one is
-- skipped, so history only records real changes. updated_by is the admin, and
-- the 0010 trigger copies it into settings_history.changed_by.
--
-- Errors: 42501 when the caller is not an admin; P0001 with the message
-- 'update_settings:<code>:<key>' otherwise, so the dashboard shows a localized
-- line by code:
--   nothing_to_save, unknown_setting, invalid_value
--
-- list_settings_history(limit, before_id) is admin only and returns the
-- changer's name with each row, which settings_history alone cannot (it has no
-- foreign key on changed_by, so the history never blocks deleting a user).

create table if not exists setting_rules (
  key text primary key,
  kind text not null check (kind in ('bool', 'int', 'number', 'piasters', 'choice', 'phone')),
  min_value numeric,
  max_value numeric,
  options jsonb,
  nullable boolean not null default false
);
alter table setting_rules enable row level security;
drop policy if exists setting_rules_admin on setting_rules;
create policy setting_rules_admin on setting_rules for select using (is_admin());

insert into setting_rules (key, kind, min_value, max_value, options, nullable) values
  ('multi_vendor_cart_enabled', 'bool', null, null, null, false),
  ('max_vendors_per_cart', 'choice', null, null, '[3, 5]', false),
  ('extra_vendor_fee_pct', 'number', 0, 100, null, false),
  ('fee_formula', 'choice', null, null, '["additive", "compounding"]', false),
  ('commission_pct', 'number', 0, 100, null, false),
  ('delivery_fee_mode', 'choice', null, null, '["flat", "per_distance"]', false),
  ('base_delivery_fee', 'piasters', 0, 100000, null, false),
  ('per_km_rate', 'piasters', 0, 100000, null, false),
  ('vendor_gap_km', 'number', 0, 50, null, false),
  ('delivery_fee_rounding', 'choice', null, null, '["down", "up"]', false),
  ('distance_factor', 'number', 1, 3, null, false),
  ('out_of_range_rule', 'choice', null, null, '["per_distance", "double"]', false),
  ('out_of_range_per_km_rate', 'piasters', 0, 100000, null, true),
  ('delivery_range_km', 'number', 1, 200, null, true),
  ('unavailable_item_cancel_min', 'int', 1, 60, null, false),
  ('vendor_alert_min', 'int', 1, 30, null, false),
  ('vendor_alert_repeat_min', 'int', 1, 30, null, false),
  ('refusal_flag_count', 'int', 1, 20, null, false),
  ('refusal_window_days', 'int', 1, 365, null, false),
  ('cancel_window_min', 'int', 0, 60, null, false),
  ('scheduled_min_lead_min', 'int', 0, 1440, null, false),
  ('scheduled_dispatch_lead_min', 'int', 0, 720, null, false),
  ('scheduled_free_cancel_before_min', 'int', 0, 1440, null, false),
  ('scheduled_vendor_release_min', 'int', 0, 1440, null, false),
  ('pickup_hold_min', 'int', 1, 1440, null, false),
  ('pickup_multi_vendor_enabled', 'bool', null, null, null, false),
  ('rider_location_interval_s', 'int', 5, 300, null, true),
  ('eta_speed_kmh', 'number', 5, 100, null, false),
  ('popular_window_days', 'int', 1, 365, null, false),
  ('new_vendor_days', 'int', 1, 365, null, false),
  ('max_saved_addresses', 'int', 1, 50, null, false),
  ('max_branch_closures', 'int', 1, 1000, null, false),
  ('help_whatsapp_number', 'phone', null, null, null, true)
on conflict (key) do nothing;

-- true when v is a legal value for the rule; null means "cleared"
create or replace function setting_value_ok(r setting_rules, v jsonb)
returns boolean
language plpgsql immutable set search_path = public as $$
begin
  if v is null or v = 'null'::jsonb then
    return r.nullable;
  end if;
  case r.kind
    when 'bool' then
      return jsonb_typeof(v) = 'boolean';
    when 'choice' then
      return r.options @> v;
    when 'phone' then
      return jsonb_typeof(v) = 'string' and (v #>> '{}') ~ '^\+?[0-9]{7,15}$';
    when 'number' then
      return jsonb_typeof(v) = 'number'
        and (v #>> '{}')::numeric between r.min_value and r.max_value;
    else
      -- int and piasters are whole numbers: money is never a fraction
      return jsonb_typeof(v) = 'number'
        and (v #>> '{}')::numeric = trunc((v #>> '{}')::numeric)
        and (v #>> '{}')::numeric between r.min_value and r.max_value;
  end case;
end;
$$;

create or replace function update_settings(p_changes jsonb)
returns int
language plpgsql security definer set search_path = public as $$
declare
  v_pair record;
  v_rule setting_rules;
  v_old jsonb;
  v_new jsonb;
  v_changed int := 0;
begin
  if auth.uid() is null or not is_admin() then
    raise exception 'only an admin can change settings' using errcode = '42501';
  end if;
  if p_changes is null or jsonb_typeof(p_changes) <> 'object' or p_changes = '{}'::jsonb then
    raise exception 'update_settings:nothing_to_save:' using errcode = 'P0001';
  end if;

  -- check every pair first, so a bad one writes nothing
  for v_pair in select key, value from jsonb_each(p_changes) order by key loop
    select * into v_rule from setting_rules where key = v_pair.key;
    if not found then
      raise exception 'update_settings:unknown_setting:%', v_pair.key using errcode = 'P0001';
    end if;
    if not setting_value_ok(v_rule, v_pair.value) then
      raise exception 'update_settings:invalid_value:%', v_pair.key using errcode = 'P0001';
    end if;
  end loop;

  for v_pair in select key, value from jsonb_each(p_changes) order by key loop
    v_new := case when v_pair.value = 'null'::jsonb then null else v_pair.value end;
    select value into v_old from settings where key = v_pair.key for update;
    if found and v_old is not distinct from v_new then
      continue;
    end if;
    insert into settings (key, value, updated_by)
    values (v_pair.key, v_new, auth.uid())
    on conflict (key) do update set value = excluded.value, updated_by = excluded.updated_by;
    v_changed := v_changed + 1;
  end loop;
  return v_changed;
end;
$$;

create or replace function list_settings_history(p_limit int default 30, p_before_id bigint default null)
returns table (id bigint, key text, old_value jsonb, new_value jsonb, changed_by_name text, at timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  if auth.uid() is null or not is_admin() then
    raise exception 'only an admin can read settings history' using errcode = '42501';
  end if;
  return query
    select h.id, h.key, h.old_value, h.new_value, u.display_name, h.at
    from settings_history h
    left join users u on u.id = h.changed_by
    where p_before_id is null or h.id < p_before_id
    order by h.id desc
    limit least(greatest(coalesce(p_limit, 30), 1), 100);
end;
$$;

revoke all on function update_settings(jsonb) from public;
revoke all on function list_settings_history(int, bigint) from public;
grant execute on function update_settings(jsonb) to authenticated;
grant execute on function list_settings_history(int, bigint) to authenticated;
