-- 0047: push notifications for order status changes.
--
-- Three pieces, all in the database so no status change can skip a push
-- (AGENTS.md rule 6: no order status changes without a push notification):
--
-- 1. unregister_device_token: sign-out removes this phone's token so the next
--    person on it gets no one else's pushes. Registering already exists
--    (register_device_token, 0027: a token moves to the latest registrant);
--    this is its counterpart.
-- 2. enqueue_order_status_notification: when an order's derived status
--    changes, one notifications row is written for the customer, carrying the
--    status code and the localization key from status_steps. No translated
--    text is stored or sent (AGENTS.md rule 2); the app renders the words.
-- 3. dispatch_notification: after the row is written, ask the send-push
--    function (supabase/functions/send-push) to deliver it, through pg_net.
--    The push is best effort and never blocks or rolls back the status change:
--    if pg_net or the function URL is not set up, the row stays 'pending' and
--    the order moves on.
--
-- The function URL is a setting (rule 5), empty until the function is
-- deployed. Nothing secret lives here: the function only sends what a pending
-- notifications row says, once.

insert into settings (key, value, description)
values ('push_function_url', 'null'::jsonb,
        'URL of the send-push function; empty means pushes stay pending')
on conflict (key) do nothing;

create or replace function unregister_device_token(p_token text)
returns void
language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'unregister_device_token:not_signed_in' using errcode = 'P0001';
  end if;
  delete from device_tokens
   where fcm_token = btrim(p_token) and user_id = v_uid;
end;
$$;

revoke execute on function unregister_device_token(text) from public, anon;
grant execute on function unregister_device_token(text) to authenticated;

-- A status change writes the customer's notification row. The step is looked
-- up in the flows of the order's parts: a step with notifies = false (set by
-- Ali in status_steps) writes nothing. A code with no step row still notifies,
-- with the default key, so a new status can never go out silent.
create or replace function enqueue_order_status_notification()
returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_notifies boolean;
  v_key text;
begin
  select coalesce(bool_or(ss.notifies), true), min(ss.text_key)
    into v_notifies, v_key
    from order_parts p
    join status_steps ss on ss.flow_code = p.flow_code and ss.code = new.derived_status
   where p.order_id = new.id;

  if not v_notifies then
    return new;
  end if;

  insert into notifications (user_id, order_id, type, status_code, text_key)
  values (new.customer_id, new.id, 'order_status', new.derived_status,
          coalesce(v_key, 'status.' || new.derived_status));
  return new;
end;
$$;

drop trigger if exists orders_status_notification on orders;
create trigger orders_status_notification
  after update of derived_status on orders
  for each row
  when (new.derived_status is not null
        and old.derived_status is distinct from new.derived_status)
  execute function enqueue_order_status_notification();

-- Ask the send-push function to deliver one notification. Everything here is
-- guarded: no pg_net, no URL, or a failed call leaves the row pending and
-- never raises, because a push problem must not undo an order status.
create or replace function dispatch_notification()
returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_url text := (select value #>> '{}' from settings where key = 'push_function_url');
begin
  if new.delivery_state <> 'pending' or v_url is null or v_url = '' then
    return new;
  end if;
  if to_regprocedure('net.http_post(text,jsonb,jsonb,jsonb,integer)') is null then
    return new;
  end if;
  begin
    execute 'select net.http_post(url := $1, body := $2, '
         || 'headers := ''{"Content-Type": "application/json"}''::jsonb)'
      using v_url, jsonb_build_object('notification_id', new.id);
  exception when others then
    null;
  end;
  return new;
end;
$$;

drop trigger if exists notifications_dispatch on notifications;
create trigger notifications_dispatch
  after insert on notifications
  for each row execute function dispatch_notification();

revoke execute on function enqueue_order_status_notification() from public, anon, authenticated;
revoke execute on function dispatch_notification() from public, anon, authenticated;
