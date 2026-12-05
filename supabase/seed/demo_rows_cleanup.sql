-- The demo rows seed_demo_menus.sh leaves on the test project, removed so the
-- customer list is the four real menus. Nothing an order depends on is ever
-- removed: a vendor an order part points at stays, and so does an item an
-- order line names. The log says what stayed and why.
begin;

create temp table doomed_vendor on commit drop as
  select v.id, v.slug from vendors v
   where v.slug = 'demo-marketak-kitchen'
      or v.attributes @> '{"demo": true}';

create temp table kept_vendor on commit drop as
  select dv.id, dv.slug from doomed_vendor dv
   where exists (select 1 from order_parts p where p.vendor_id = dv.id)
      or exists (select 1 from order_items oi join items i on i.id = oi.item_id
                  where i.vendor_id = dv.id);

delete from items i
 where (i.attributes @> '{"demo": true}' or i.vendor_id in (select id from doomed_vendor))
   and i.vendor_id not in (select id from kept_vendor)
   and not exists (select 1 from order_items oi where oi.item_id = i.id);

delete from categories c
 where (c.name @> '{"demo": true}' or c.vendor_id in (select id from doomed_vendor))
   and c.vendor_id not in (select id from kept_vendor)
   and not exists (select 1 from items i where i.category_id = c.id);

delete from vendors v
 where v.id in (select id from doomed_vendor)
   and v.id not in (select id from kept_vendor);

select 'demo vendors found: ' || count(*) || coalesce(' (' || string_agg(slug, ', ' order by slug) || ')', '')
  from doomed_vendor;
select 'demo vendors kept because an order depends on them: '
       || coalesce((select string_agg(slug, ', ' order by slug) from kept_vendor), 'none');
select 'active vendors left: ' || count(*) from vendors where status = 'active';
select 'order parts pointing at a missing vendor: ' || count(*)
  from order_parts p where not exists (select 1 from vendors v where v.id = p.vendor_id);

commit;
