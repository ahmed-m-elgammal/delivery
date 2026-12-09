-- 0153: the support number behind the order screens (rules-v1 6.2).
--
-- Ali 82872670 (Telegram, 9 Dec 2026): support reaches his own number, by call
-- and by WhatsApp, from the customer order screens. The number is a dashboard
-- setting (0010 seeds the key, 0049 gives it its phone rule), never a literal
-- in a screen, so it is set here and Ali can change it on the Settings screen
-- without a release.
--
-- One number serves both controls: the app builds the `tel:` and `wa.me` links
-- from the same digits, and the phone rule on the setting already asks for the
-- country code, digits only.

update settings
   set value = '"+201025846123"'::jsonb,
       description = 'Support number behind the Call and WhatsApp controls on the order screens'
 where key = 'help_whatsapp_number';
