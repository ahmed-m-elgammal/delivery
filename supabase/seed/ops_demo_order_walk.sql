-- Ali's live order af107049 has one half at the demo vendor, where he is not
-- staffed, so the vendor action refuses and it would sit at placed forever.
-- This walks that half through the same events the app writes (order_events
-- drives the part status, its timestamps and the order's derived status),
-- one minute apart, so his phone walks with it. Reads first, then the steps.
\set part '0df799d9-782e-4041-ba33-27d9dfe0f11f'
\set quiet 'on'

select 'vendors: ' || v.slug || ' | ' || (v.name ->> 'en') || ' | ' || v.status
       || ' | branch: ' || coalesce((select b.name || ' - ' || b.address from vendor_branches b
                                      where b.vendor_id = v.id and b.is_active limit 1), 'none')
  from vendors v
 where v.slug in ('rokna-cafe', 'pizza-corner', 'crepe-corner', 'teby', 'demo-marketak-kitchen')
 order by v.slug;

select 'pizza corner rows: ' || v.id || ' | ' || v.slug || ' | ' || (v.name ->> 'en') || ' | '
       || v.status || ' | created ' || v.created_at::date || ' | orders '
       || (select count(*) from order_parts p where p.vendor_id = v.id)
  from vendors v
 where v.id::text like '8998634a%' or v.id::text like 'cee72023%';

select 'order parts: part ' || p.id || ' | vendor ' || v.id || ' ' || (v.name ->> 'en')
       || ' | status ' || p.status_code || ' | items '
       || (select count(*) from order_items oi where oi.part_id = p.id)
       || ' | order derived ' || o.derived_status
  from order_parts p join vendors v on v.id = p.vendor_id join orders o on o.id = p.order_id
 where p.order_id::text like 'af107049%'
 order by v.slug;

select 'before: part ' || p.status_code || ', order ' || o.derived_status
  from order_parts p join orders o on o.id = p.order_id where p.id = :'part';

insert into order_events (order_id, part_id, status_code, actor_role, at)
select p.order_id, p.id, 'accepted',
       case when 'vendor_staff' = any(ss.set_by_roles) then 'vendor_staff' else ss.set_by_roles[1] end,
       now()
  from order_parts p join status_steps ss on ss.flow_code = p.flow_code and ss.code = 'accepted'
 where p.id = :'part'
   and not exists (select 1 from order_events e where e.part_id = p.id and e.status_code = 'accepted');
select 'after accepted: part ' || p.status_code || ', order ' || o.derived_status || ' at ' || now()
  from order_parts p join orders o on o.id = p.order_id where p.id = :'part';
select pg_sleep(60);

insert into order_events (order_id, part_id, status_code, actor_role, at)
select p.order_id, p.id, 'preparing',
       case when 'vendor_staff' = any(ss.set_by_roles) then 'vendor_staff' else ss.set_by_roles[1] end,
       now()
  from order_parts p join status_steps ss on ss.flow_code = p.flow_code and ss.code = 'preparing'
 where p.id = :'part'
   and not exists (select 1 from order_events e where e.part_id = p.id and e.status_code = 'preparing');
select 'after preparing: part ' || p.status_code || ', order ' || o.derived_status || ' at ' || now()
  from order_parts p join orders o on o.id = p.order_id where p.id = :'part';
select pg_sleep(60);

insert into order_events (order_id, part_id, status_code, actor_role, at)
select p.order_id, p.id, 'ready',
       case when 'vendor_staff' = any(ss.set_by_roles) then 'vendor_staff' else ss.set_by_roles[1] end,
       now()
  from order_parts p join status_steps ss on ss.flow_code = p.flow_code and ss.code = 'ready'
 where p.id = :'part'
   and not exists (select 1 from order_events e where e.part_id = p.id and e.status_code = 'ready');
select 'after ready: part ' || p.status_code || ', order ' || o.derived_status || ' at ' || now()
  from order_parts p join orders o on o.id = p.order_id where p.id = :'part';

-- a vendor nobody staffs must not stay orderable: suspended, not deleted,
-- because order parts still point at it
update vendors set status = 'suspended'
 where id::text like 'dcfb42ef%' and status <> 'suspended';
select 'demo vendor now: ' || string_agg(slug || '=' || status, ', ')
  from vendors where id::text like 'dcfb42ef%';
select 'vendors a customer can order from now: ' || string_agg(slug, ', ' order by slug)
  from vendors where status = 'active';
