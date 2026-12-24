-- 0280: the shop hears a new order in its own dashboard (Ali, 21 Dec 2026).
--
-- His words, in the design he settled: "yes shop gets an sms of the order too +
-- notifications in the dashboard too". The SMS half waits on real branch phone
-- numbers. This is the dashboard half, and it stands on its own.
--
-- What is wrong today: a shop is told nothing. The notifications table is
-- written only by 0047, and only for the customer; 0056 raises an alerts row
-- for Ali after vendor_alert_min, which reaches the wrong person entirely. A
-- vendor who is not looking at the board therefore never learns an order came
-- in, and the customer waits for food nobody started.
--
-- This reuses the machinery that already exists rather than adding a second
-- one: the same notifications table (0011), its per-person read state
-- (read_at), its own-rows RLS (0017/0023) and the same Realtime channel shape
-- the board already runs on (0050). Nothing is added for the customer or the
-- rider, and nothing in their path changes.
--
-- Who gets a row: every vendor_staff member of the shop the order is for, one
-- row each, because read state is per person and two people on two devices must
-- both be told. Held parts (Q27) write nothing until the hold is released: a
-- shop cannot act on an order it is not allowed to see, and an alert about it
-- would be noise.
--
-- Why delivery_state is 'sent' at insert: this row's channel is the dashboard,
-- not Firebase. dispatch_notification (0047) only asks FCM for a row that is
-- still 'pending', so a vendor row is never turned into a push that would fail
-- for want of a phone token. The customer's push is untouched.
--
-- Numbering: 0237-0279 are taken by the wallet branch in flight, so this file
-- takes 0280 and the two can merge in either order without two files sharing a
-- number.

-- The vendor reads its own rows newest first, unread counted separately.
create index if not exists notifications_vendor_order_idx
  on notifications (user_id, created_at desc)
  where type = 'vendor_new_order';

-- One row per member of the shop, written when the part becomes visible to it.
create or replace function enqueue_vendor_order_notification()
returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  -- only a part that is waiting for the shop, and only one it can see
  if new.status_code <> 'placed' or new.is_held then
    return new;
  end if;

  insert into notifications (user_id, order_id, part_id, type, status_code,
                             text_key, params, delivery_state, sent_at)
  select s.user_id, new.order_id, new.id, 'vendor_new_order', 'placed',
         'vendor.new_order',
         jsonb_build_object('order_code', order_code(new.order_id)),
         'sent', now()
    from vendor_staff s
   where s.vendor_id = new.vendor_id
     -- a part placed held and released later must not be announced twice
     and not exists (select 1 from notifications n
                      where n.part_id = new.id
                        and n.user_id = s.user_id
                        and n.type = 'vendor_new_order');
  return new;
end;
$$;

drop trigger if exists order_parts_vendor_notification on order_parts;
create trigger order_parts_vendor_notification
  after insert on order_parts
  for each row execute function enqueue_vendor_order_notification();

-- A hold released is the moment the shop first sees the order (0202), so it is
-- the moment to tell it.
drop trigger if exists order_parts_vendor_notification_released on order_parts;
create trigger order_parts_vendor_notification_released
  after update of is_held on order_parts
  for each row
  when (old.is_held and not new.is_held)
  execute function enqueue_vendor_order_notification();

-- The dashboard listens for its own rows. RLS (notifications_own) decides what
-- a subscriber may receive, so a channel can never carry another person's row.
do $$
begin
  if not exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    create publication supabase_realtime;
  end if;
  if not exists (
    select 1 from pg_publication_tables
     where pubname = 'supabase_realtime'
       and schemaname = 'public' and tablename = 'notifications'
  ) then
    alter publication supabase_realtime add table public.notifications;
  end if;
end;
$$;

-- What the bell and its list read: the caller's own rows for one branch, with
-- the order code, how many items, and the step the part is on now, so a list
-- item can say whether it is still waiting instead of implying it is. Bounded
-- payload (docs/dashboard-realtime.md rule 3): no customer, no lines, no money.
create or replace function vendor_notifications(p_branch_id uuid, p_limit int default 20)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_vendor uuid;
  v_items jsonb;
  v_unread int;
begin
  if v_uid is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  select vendor_id into v_vendor from vendor_branches where id = p_branch_id;
  if v_vendor is null or not is_vendor_member(v_vendor) then
    raise exception 'vendor_order:not_your_order' using errcode = 'P0001';
  end if;

  select coalesce(jsonb_agg(recent.item order by recent.created_at desc, recent.id desc), '[]'::jsonb)
    into v_items
    from (
      select n.created_at, n.id,
             jsonb_build_object(
               'id', n.id,
               'part_id', n.part_id,
               'order_code', coalesce(n.params ->> 'order_code', order_code(n.order_id)),
               'item_count', coalesce((
                 select sum(i.quantity) from order_items i
                  where i.part_id = n.part_id and i.cancelled_at is null), 0),
               'created_at', n.created_at,
               'read_at', n.read_at,
               'part_status', p.status_code) as item
        from notifications n
        join order_parts p on p.id = n.part_id
       where n.user_id = v_uid and n.type = 'vendor_new_order'
         and p.branch_id = p_branch_id
       order by n.created_at desc, n.id desc
       limit greatest(1, least(coalesce(p_limit, 20), 50))
    ) recent;

  select count(*) into v_unread
    from notifications n
    join order_parts p on p.id = n.part_id
   where n.user_id = v_uid and n.type = 'vendor_new_order'
     and n.read_at is null and p.branch_id = p_branch_id;

  return jsonb_build_object('unread', v_unread, 'items', v_items);
end;
$$;

-- Seen is the only thing a person changes here, and only on their own rows.
create or replace function mark_vendor_notifications_read(p_ids uuid[])
returns int
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_count int;
begin
  if v_uid is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  update notifications set read_at = now()
   where user_id = v_uid and type = 'vendor_new_order'
     and read_at is null
     and id = any(coalesce(p_ids, '{}'::uuid[]));
  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke execute on function enqueue_vendor_order_notification() from public, anon, authenticated;
revoke execute on function vendor_notifications(uuid, int) from public, anon;
revoke execute on function mark_vendor_notifications_read(uuid[]) from public, anon;
grant execute on function vendor_notifications(uuid, int) to authenticated;
grant execute on function mark_vendor_notifications_read(uuid[]) to authenticated;
