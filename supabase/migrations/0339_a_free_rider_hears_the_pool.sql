-- 0339: a free rider hears an order the moment it enters the pool.
--
-- Ali, 25 Dec 2026: one push to every rider who is free when an order becomes
-- available - online, on a shift, not already holding an order - and to nobody
-- else. Tapping it opens that order.
--
-- The push hangs on "became claimable", not on the four ways a part gets
-- there (auto-accept at placement, status to ready, a hold released, a rider
-- dropping). A fifth way added later would otherwise fill the pool silently.
-- Claimable is part_waiting_for_rider (0129) for the part, and no bag of the
-- order already carried by a rider, which is the pool's own condition (0109).
--
-- One invocation per order, not one per rider: the trigger writes a single
-- push_dispatches row for the order, and the function resolves that order's
-- riders once and sends N messages inside that one call. push_dispatches is
-- the small record that explains a delivery afterwards without a row per
-- rider. It is not a notifications row: a notifications row means "tell this
-- person about their order", and the pool has no person yet.
--
-- Nothing here writes words (rule 2). The row carries the type; the function
-- sends the localization keys; each phone renders them in its own language.

create table if not exists push_dispatches (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('pool', 'announcement')),
  type text not null,
  order_id uuid references orders (id) on delete cascade,
  part_id uuid references order_parts (id) on delete set null,
  announcement_id uuid,
  state text not null default 'pending'
    check (state in ('pending', 'sent', 'failed', 'skipped')),
  target_count int,
  sent_count int,
  dropped_count int,
  failed_count int,
  scheduled_for timestamptz not null default now(),
  created_at timestamptz not null default now(),
  started_at timestamptz,
  finished_at timestamptz,
  note text
);

comment on table push_dispatches is
  'One row per push the server decided to send, as a batch: the order pool push (kind pool) and an admin announcement (kind announcement). The function fills the counts; the state says whether it went.';
comment on column push_dispatches.note is
  'Why a dispatch was refused or failed, in a few words. Never user-visible text.';

alter table push_dispatches enable row level security;

drop policy if exists push_dispatches_admin_read on push_dispatches;
create policy push_dispatches_admin_read on push_dispatches
  for select to authenticated using (is_admin());

-- One pending pool push per order at a time. Two bags of one order becoming
-- claimable together are one order to tell riders about, not two pushes.
create unique index if not exists push_dispatches_one_pending_pool
  on push_dispatches (order_id) where kind = 'pool' and state = 'pending';

create index if not exists push_dispatches_recent
  on push_dispatches (created_at desc);

-- A rider free to take this order now: platform rider, online, on an open
-- shift, under the active-claim cap, not already holding a bag of it, and the
-- order still has a bag waiting. Every condition is read from the tables that
-- own it, so the push cannot drift from what rider_claim (0109) accepts.
create or replace function rider_can_take_order(p_rider uuid, p_order_id uuid)
returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select exists (
    select 1
      from riders r
     where r.user_id = p_rider
       and r.vendor_id is null
       and r.is_online
       and rider_open_shift_id(p_rider) is not null
       and rider_active_claim_count(p_rider)
           < greatest(1, coalesce(setting_num('rider_max_active_claims'), 1)::int)
       and not exists (select 1 from order_parts q
                        where q.order_id = p_order_id and q.rider_id = p_rider)
       -- a delivered bag is terminal and does not hold the order (0132): the
       -- bag left behind still reaches the pool, so it must still be pushed
       and not exists (select 1 from order_parts q
                        join status_steps qs
                          on qs.flow_code = q.flow_code and qs.code = q.status_code
                        where q.order_id = p_order_id and q.rider_id is not null
                          and not qs.is_terminal)
       and exists (select 1 from order_parts p
                    where p.order_id = p_order_id
                      and part_waiting_for_rider(p.fulfilment, p.delivery_mode,
                                                 p.status_code, p.rider_id,
                                                 p.is_held, p.needs_preparation))
  )
$$;

comment on function rider_can_take_order(uuid, uuid) is
  'A rider who would be allowed to claim this order right now. The push audience and nothing else: rider_claim is still the only way to take an order.';

-- The phones to send an order's pool push to: every free rider's device, with
-- the language that device reads. Resolved in one query, so one invocation
-- serves every rider.
create or replace function pool_push_targets(p_order_id uuid)
returns table (fcm_token text, locale text)
language sql stable security definer set search_path = public, pg_temp as $$
  select distinct dt.fcm_token, coalesce(nullif(dt.locale, ''), 'ar')
    from riders r
    join device_tokens dt on dt.user_id = r.user_id
   where rider_can_take_order(r.user_id, p_order_id)
$$;

comment on function pool_push_targets(uuid) is
  'Device tokens of the riders free to take the order, each with the language that phone reads. Empty when nobody is free, which is a dispatch with zero targets, not an error.';

-- The trigger: a part became claimable and the order was not claimable before.
create or replace function enqueue_pool_push() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_before boolean := false;
  v_now boolean;
begin
  if not coalesce(setting_bool('push_pool_enabled'), true) then
    return new;
  end if;

  v_now := part_waiting_for_rider(new.fulfilment, new.delivery_mode,
                                  new.status_code, new.rider_id, new.is_held,
                                  new.needs_preparation)
           and not exists (select 1 from order_parts q
                            join status_steps qs
                              on qs.flow_code = q.flow_code
                             and qs.code = q.status_code
                            where q.order_id = new.order_id
                              and q.rider_id is not null
                              and not qs.is_terminal);

  if tg_op = 'UPDATE' then
    v_before := part_waiting_for_rider(old.fulfilment, old.delivery_mode,
                                       old.status_code, old.rider_id, old.is_held,
                                       old.needs_preparation)
                and not exists (select 1 from order_parts q
                                 join status_steps qs
                                   on qs.flow_code = q.flow_code
                                  and qs.code = q.status_code
                                 where q.order_id = old.order_id
                                   and q.rider_id is not null
                                   and not qs.is_terminal);
  end if;

  if not v_now or v_before then
    return new;
  end if;

  -- a pending row left behind by a failed call must not silence this order
  update push_dispatches
     set state = 'failed', note = 'dispatch_never_ran', finished_at = now()
   where kind = 'pool' and order_id = new.order_id and state = 'pending'
     and created_at < now() - interval '2 minutes';

  insert into push_dispatches (kind, type, order_id, part_id)
  values ('pool', 'rider_pool', new.order_id, new.id)
  on conflict (order_id) where kind = 'pool' and state = 'pending' do nothing;

  return new;
end $$;

drop trigger if exists order_parts_pool_push on order_parts;
create trigger order_parts_pool_push
  -- every column part_waiting_for_rider reads (0129): a part that becomes
  -- claimable because it stopped needing preparation, or because it switched to
  -- platform riders, has to push too
  after insert or update of status_code, rider_id, is_held, fulfilment,
    delivery_mode, needs_preparation on order_parts
  for each row execute function enqueue_pool_push();

-- Hand the row to send-push, once, guarded exactly as 0047 guards its own
-- call: no pg_net, no URL, or a failed call leaves the row pending and never
-- raises, because a push problem must not undo an order.
create or replace function dispatch_push_row() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_url text := (select value #>> '{}' from settings where key = 'push_function_url');
begin
  if new.state <> 'pending' or new.scheduled_for > now() then
    return new;
  end if;
  if v_url is null or v_url = '' then
    return new;
  end if;
  if to_regprocedure('net.http_post(text,jsonb,jsonb,jsonb,integer)') is null then
    return new;
  end if;
  begin
    execute 'select net.http_post(url := $1, body := $2, '
         || 'headers := ''{"Content-Type": "application/json"}''::jsonb)'
      using v_url, jsonb_build_object('dispatch_id', new.id);
  exception when others then
    null;
  end;
  return new;
end $$;

drop trigger if exists push_dispatches_dispatch on push_dispatches;
create trigger push_dispatches_dispatch
  after insert on push_dispatches
  for each row execute function dispatch_push_row();

revoke execute on function rider_can_take_order(uuid, uuid) from public, anon, authenticated;
revoke execute on function pool_push_targets(uuid) from public, anon, authenticated;
-- send-push calls this by RPC with the service-role key. Without this grant the
-- call answers 403, the function throws, and every pool dispatch is recorded
-- and never delivered: the feature would be a silent no-op.
grant execute on function pool_push_targets(uuid) to service_role;
revoke execute on function enqueue_pool_push() from public, anon, authenticated;
revoke execute on function dispatch_push_row() from public, anon, authenticated;
