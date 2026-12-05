-- Two seeded flow names are wrong where they live rather than where they are
-- read, which is why they survived: nothing selects status_flows.name yet, so
-- the first screen that shows a flow label would be the first thing to surface
-- a stranger's brand. Platform delivery named another company's product, and
-- the vendor's own rider carried the word the product no longer uses.
--
-- The English labels are right and stay; only the Arabic value is replaced, and
-- jsonb_set leaves the rest of the object alone.
update status_flows
set name = jsonb_set(name, '{ar}', to_jsonb('توصيل عبر ماركتك'::text))
where code = 'delivery_platform';

update status_flows
set name = jsonb_set(name, '{ar}', to_jsonb('توصيل بطيار المحل'::text))
where code = 'delivery_own_rider';
