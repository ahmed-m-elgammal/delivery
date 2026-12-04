-- 0054: the service area the app names (Ali, 4 Dec: one governorate, one city
-- for launch). North Sinai and Arish, labels only: no distance cap and no
-- boundary, so place_order and delivery_range_km are untouched.
--
-- Two settings rows, not constants (rule 5), each carrying both languages so a
-- screen in either language reads its own. The checkout line shows the city
-- name only; the governorate is here for the dashboard and for the day the
-- area grows.
--
-- The keys have to be public to be read by the app, and public means listed in
-- public_settings_keys() (0018), so this replaces that function with the same
-- list plus the two new keys. One definition, not a second copy.

create or replace function public_settings_keys() returns text[]
language sql immutable as $$
  select array[
    'help_whatsapp_number', 'cancel_window_min', 'unavailable_item_cancel_min',
    'scheduled_min_lead_min', 'scheduled_free_cancel_before_min',
    'pickup_hold_min', 'multi_vendor_cart_enabled', 'max_vendors_per_cart',
    'pickup_multi_vendor_enabled', 'service_area_governorate',
    'service_area_city']
$$;

insert into settings (key, value, description) values
  ('service_area_governorate', '{"ar": "شمال سيناء", "en": "North Sinai"}',
   'The governorate the app serves; North Sinai only for launch (Ali, 4 Dec)'),
  ('service_area_city', '{"ar": "العريش", "en": "Arish"}',
   'The city the app serves and the name checkout shows; Arish only for launch (Ali, 4 Dec)')
on conflict (key) do update
  set value = excluded.value,
      description = excluded.description;
