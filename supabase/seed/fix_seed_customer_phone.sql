-- One-off data fix for the test project: the seeded order customer was written
-- with phone 01000000000, which the function tests use as their "belongs to
-- nobody" case (048_admin_vendor_management), so admin_assign_vendor_staff_by_phone
-- stopped being refused there. The row stays - four orders reference it as
-- customer_id - only the phone goes. Idempotent.
update users set phone = null
 where id = '9d685827-22e8-472e-a679-9015ef97f935'
   and phone is not null;
update users set phone = null
 where lower(btrim(email)) = 'seed-customer@marketak.test'
   and phone is not null;
select 'seed customers holding a phone now: ' || count(*)
  from users where lower(btrim(email)) = 'seed-customer@marketak.test' and phone is not null;
select 'users resolving to 01000000000: ' || count(*)
  from users where regexp_replace(coalesce(phone, ''), '[^0-9]', '', 'g')
                in ('01000000000', '201000000000');
