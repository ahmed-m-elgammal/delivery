-- Why Ali's phone stayed quiet: read the order's events, its notifications and
-- what pg_net answered, in one place. Read-only.
\set oid 'af107049-43db-40f0-85f2-dd966517018d'

select 'event: ' || e.status_code || ' | ' || e.actor_role || ' | ' || e.at
  from order_events e where e.order_id = :'oid' order by e.at;
select 'part: ' || p.id || ' | vendor ' || v.slug || ' | ' || p.status_code
  from order_parts p join vendors v on v.id = p.vendor_id where p.order_id = :'oid' order by v.slug;
select 'derived_status: ' || coalesce(o.derived_status, 'null') || ' at ' || now()
  from orders o where o.id = :'oid';

select 'notifications rows: ' || count(*) from notifications where order_id = :'oid';
select 'notification: ' || n.status_code || ' | ' || n.delivery_state
       || ' | created ' || n.created_at || ' | sent ' || coalesce(n.sent_at::text, 'null')
       || ' | user ' || left(n.user_id::text, 8)
  from notifications n where n.order_id = :'oid' order by n.created_at;

select 'push_function_url set: ' || case when coalesce((select value #>> '{}' from settings
         where key = 'push_function_url'), '') = '' then 'NO (empty) - dispatch_notification returns early, nothing is sent'
         else (select value #>> '{}' from settings where key = 'push_function_url') end;

select 'notifications pending overall: ' || count(*) from notifications where delivery_state = 'pending';
select 'pg_net available: ' || case when to_regclass('net._http_response') is null then 'no table' else 'yes' end;
select 'pg_net responses in the last 2 hours: ' || count(*)
  from net._http_response where created > now() - interval '2 hours';
select 'pg_net: ' || id || ' | status ' || status_code || ' | ' || created || ' | '
       || left(regexp_replace(coalesce(content, ''), '\s+', ' ', 'g'), 300)
  from net._http_response where created > now() - interval '2 hours'
 order by created desc limit 10;
