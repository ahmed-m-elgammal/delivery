-- A few real offers for the deals rail on the test home screen.
--
-- Test project only: the only caller is the seed demo menus workflow, whose
-- connection is the marketak-test project. Idempotent - it adds an offer only
-- to a vendor that has no live approved one - so a second run changes nothing.
begin;

with picked as (
  select id, row_number() over (order by slug) as rn
  from vendors
  where status = 'active'
  order by slug
  limit 3
)
insert into vendor_offers (vendor_id, label, starts_at, ends_at, status, reviewed_at)
select
  p.id,
  case p.rn
    when 1 then jsonb_build_object('ar', 'خصم ٢٠٪ على أول طلب', 'en', '20% off your first order')
    when 2 then jsonb_build_object('ar', 'توصيل مجاني فوق ١٥٠ ج.م', 'en', 'Free delivery over 150 EGP')
    else jsonb_build_object('ar', 'خصم ١٠٪ على الحلويات', 'en', '10% off desserts')
  end,
  now() - interval '1 day',
  now() + interval '7 days',
  'approved',
  now()
from picked p
where not exists (
  select 1 from vendor_offers vo
  where vo.vendor_id = p.id and vo.status = 'approved' and vo.ends_at > now()
);

select count(*) as approved_offers_live from vendor_offers
where status = 'approved' and ends_at > now();

commit;
