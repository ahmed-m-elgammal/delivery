-- 0205: the switch that shows the rider request row, and what it is for.
--
-- Ali's rollout switch for the rider request row in the customer app. Off is
-- what every build before this one does, and off is the default in the
-- database. Once he starts onboarding his first riders with an access code
-- (0204) the row goes on for everyone, and the App Store reviewer takes the
-- same path as a rider rather than a special one: that is what keeps the
-- feature disclosed instead of a review trick.
--
-- It is server-side so the switch needs no release. It is the door and the
-- lock at once: the code field lives inside the screen this row opens, so with
-- the switch off the app has nowhere to type a code. redeem_role_code is not
-- gated on it, which is what matters if the switch is ever turned off again
-- after riders are in: their role is untouched.
--
-- The app reads it with the other customer-facing keys (0018), so it is added
-- to public_settings_keys(); the dashboard writes it through update_settings
-- (0049), which checks every value against setting_rules.

insert into settings (key, value, description)
values ('rider_self_signup_enabled', 'false'::jsonb,
        'Show the become-a-rider row in the customer app, which is also the only way to type an access code.')
on conflict (key) do nothing;

create or replace function public_settings_keys() returns text[]
language sql immutable as $$
  select array[
    'help_whatsapp_number', 'cancel_window_min', 'unavailable_item_cancel_min',
    'scheduled_min_lead_min', 'scheduled_free_cancel_before_min',
    'pickup_hold_min', 'multi_vendor_cart_enabled', 'max_vendors_per_cart',
    'pickup_multi_vendor_enabled', 'service_area_governorate',
    'service_area_city', 'rider_self_signup_enabled']
$$;

insert into setting_rules (key, kind, min_value, max_value, options, nullable)
values ('rider_self_signup_enabled', 'bool', null, null, null, false)
on conflict (key) do nothing;
