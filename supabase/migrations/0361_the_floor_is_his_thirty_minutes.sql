-- 0361: the floor is Ali's thirty minutes, not the seed's sixty.
--
-- 0010 seeded scheduled_min_lead_min at 60 as a placeholder. His decision on
-- 24 Dec: home food is scheduled orders only, at least 30 minutes ahead,
-- because a mom cannot cook many orders in one rush hour. 0351 and 0354 both
-- read this setting rather than a constant, so bringing the product to his
-- number is one row moving - which is the case a settings value is for.
--
-- Written as an update plus a guarded insert so it lands on a project that
-- carries the seed row and on one that somehow does not.

update settings set value = '30' where key = 'scheduled_min_lead_min';

insert into settings (key, value, description)
select 'scheduled_min_lead_min', '30', 'Earliest scheduled time, minutes from now'
 where not exists (select 1 from settings where key = 'scheduled_min_lead_min');
