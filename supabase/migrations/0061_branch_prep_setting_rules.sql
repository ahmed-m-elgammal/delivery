-- 0061: rules for the branch prep-time settings, so the admin Settings screen
-- and update_settings (0049) agree on their bounds. Idempotent.
--
-- push_function_url has no rule on purpose: it is a deployment address, not
-- something an admin edits from the dashboard. update_settings refuses a key
-- without a rule (unknown_setting), so it cannot be changed from the screen.
-- setting_rules has no text kind and 0049's check list is not widened here.
insert into setting_rules (key, kind, min_value, max_value, options, nullable) values
  ('branch_prep_time_min', 'int', 1, 240, null, false),
  ('branch_prep_time_max', 'int', 1, 480, null, false)
on conflict (key) do nothing;
