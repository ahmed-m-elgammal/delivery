-- 0315: a shop that cannot work the dashboard can confirm and prepare its own
-- orders, and the console says which shops do.
--
-- Ali, 24 Dec 2026 (Signal): one flag per shop in the admin dashboard, and with
-- it on, "the order confirms itself and marks itself prepared so a rider can be
-- assigned and go and collect", for the restaurants that cannot work the
-- dashboard yet. His constraint, in his words: "minimal change and cost".
--
-- One column on the shop, off for every shop that exists, so nothing anywhere
-- changes until an admin turns it on:
--
--   vendors.auto_confirm
--
-- Where it acts: place_order inserts the part, and a DEFERRED constraint trigger
-- on order_parts reads the shop at COMMIT - after place_order has written its own
-- 'placed' event and its no-preparation acceptance (0166:306-315). Deferred, so
-- the automatic path cannot race the function that places the order, cannot move
-- a part before that function has finished with it, and sees the part in the
-- state it was actually left in ('placed' when the food needs preparing,
-- 'accepted' when it does not).
--
-- HOW it acts is the point of the file. order_part_advance is vendor_order_action's
-- own body with the identity checks lifted out: the same action list, the same
-- status preconditions, the same events written with the same actor_role, the
-- same prep-time argument. vendor_order_action keeps its guard and calls it, and
-- the automatic path calls it too - the accepted + preparing pair a vendor's
-- Accept tap writes, then the ready a vendor's Ready tap writes. There is no
-- second way to move an order forward, so the timeline, the customer's pushes
-- and the ledger see exactly what a real confirmation produces (AGENTS.md rule 6).
--
-- The automatic actor is 'system' with a null actor_id and meta.source
-- 'auto_confirm' - the shape 0119 and 0198 already use for an automatic step, so
-- the timeline says what happened and who did not do it. 0026 refuses a role the
-- step does not name, so 'system' is added to the three steps this path writes.
--
-- What it deliberately does not touch:
--   * a held part (Q27): a hold is a decision that the order does not move yet,
--     and 0198 is the only door that releases it;
--   * a pickup part: ready_for_pickup tells the customer to come and collect, and
--     food that does not exist yet is worse than a slow order;
--   * the prep time: the flag marks the order ready at the moment it lands, by
--     Ali's decision of 24 Dec 2026, so order_parts.prep_time_min is not read here.
--
-- admin_edit_vendor gains the flag as its fifth argument (null = leave it as it
-- is, so a caller that does not know the field cannot clear it), and
-- admin_vendors_list answers it so the list can show which shops are on auto.

alter table vendors
  add column auto_confirm boolean not null default false;
comment on column vendors.auto_confirm is
  'When true, an incoming delivery order of this shop is accepted, put in preparation and marked ready at placement, through vendor_order_action''s own path (0315). Set from the console edit screen; off by default so nothing changes until an admin turns it on.';

-- 0026 refuses an event whose role the step does not name. These are the three
-- steps the automatic path writes; a vendor's own tap keeps actor_role
-- vendor_staff and is unaffected.
update status_steps
   set set_by_roles = array_append(set_by_roles, 'system')
 where code in ('accepted', 'preparing', 'ready')
   and not ('system' = any (set_by_roles));

-- The body vendor_order_action carried (0150, which is 0133's body with 0150's
-- reject guard and 0106's lock order), callable by the two paths allowed to make
-- it: the vendor's own tap, after its guard, and the automatic confirmation,
-- after its own checks. Internal: no client grant.
create or replace function order_part_advance(
  p_part_id uuid,
  p_action text,
  p_prep_min int,
  p_actor uuid,
  p_actor_role text,
  p_meta jsonb default null
) returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_part order_parts%rowtype;
  v_order_id uuid;
  v_status text;
  v_other_rider uuid;
begin
  -- The parent order row is locked before the part row. Every order-level
  -- writer (cancel_order, admin_cancel_order, admin_assign_rider) locks them in
  -- that order; locking the part first deadlocked, because the order_events
  -- insert below needs a key share on the order row those callers hold while
  -- they wait for the part row this call holds (0106, 0150).
  select order_id into v_order_id from order_parts where id = p_part_id;
  if v_order_id is not null then
    perform 1 from orders where id = v_order_id for update;
  end if;
  select * into v_part from order_parts where id = p_part_id for update;
  if not found or v_part.is_held then
    raise exception 'vendor_order:not_your_order' using errcode = 'P0001';
  end if;
  if p_action not in ('accept', 'reject', 'ready',
                      'collected', 'picked_up', 'on_the_way', 'delivered') then
    raise exception 'vendor_order:invalid_action' using errcode = 'P0001';
  end if;

  -- Ali, 8 Dec 2026: a vendor may reject a part the system accepted for him
  -- (0119) up to the moment a rider is assigned to the order (0150).
  if p_action = 'accept' and v_part.status_code <> 'placed' then
    raise exception 'vendor_order:not_new' using errcode = 'P0001';
  end if;
  if p_action = 'reject' then
    -- ready is the last step a rejection may come from. Past it the bag is
    -- with somebody: picked_up on an own-rider part, and the platform-rider
    -- case is refused by the assignment check below. ready_for_pickup is out
    -- too, because there the customer is already at the counter.
    if v_part.status_code not in ('placed', 'accepted', 'preparing', 'ready') then
      raise exception 'vendor_order:not_new' using errcode = 'P0001';
    end if;
    -- one order, one rider (0102): a rider on any bag of this order is a
    -- rider already moving on it, so the vendor's window has closed
    if exists (select 1 from order_parts q
                where q.order_id = v_part.order_id and q.rider_id is not null) then
      raise exception 'vendor_order:rider_assigned' using errcode = 'P0001';
    end if;
  end if;
  if p_action = 'ready' and v_part.status_code not in ('accepted', 'preparing') then
    raise exception 'vendor_order:not_preparing' using errcode = 'P0001';
  end if;
  -- the two flows that end at the vendor, and the step each one moves from
  if p_action = 'collected' and v_part.fulfilment <> 'pickup' then
    raise exception 'vendor_order:not_pickup' using errcode = 'P0001';
  end if;
  if p_action in ('picked_up', 'on_the_way', 'delivered')
     and coalesce(v_part.delivery_mode, '') <> 'own_riders' then
    raise exception 'vendor_order:not_own_rider' using errcode = 'P0001';
  end if;
  v_status := case p_action
    when 'collected'  then 'ready_for_pickup'
    when 'picked_up'  then 'ready'
    when 'on_the_way' then 'picked_up'
    when 'delivered'  then 'on_the_way'
  end;
  if v_status is not null and v_part.status_code <> v_status then
    raise exception 'vendor_order:wrong_step' using errcode = 'P0001';
  end if;

  if p_action = 'accept' then
    if p_prep_min is not null and (p_prep_min < 1 or p_prep_min > 240) then
      raise exception 'vendor_order:invalid_prep' using errcode = 'P0001';
    end if;
    if p_prep_min is not null then
      update order_parts set prep_time_min = p_prep_min where id = p_part_id;
    end if;
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role, meta)
    values (v_part.order_id, p_part_id, 'accepted', p_actor, p_actor_role, p_meta),
           (v_part.order_id, p_part_id, 'preparing', p_actor, p_actor_role, p_meta);
  elsif p_action = 'reject' then
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role, meta)
    values (v_part.order_id, p_part_id, 'rejected', p_actor, p_actor_role, p_meta);
  elsif p_action = 'ready' then
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role, meta)
    values (v_part.order_id, p_part_id,
            case v_part.fulfilment when 'pickup' then 'ready_for_pickup' else 'ready' end,
            p_actor, p_actor_role, p_meta);

    -- A bag that becomes ready on an order a rider already carries goes to that
    -- rider (0130, 0133). Unchanged by 0315: the automatic path runs this too,
    -- which is what "the same path" means.
    if v_part.fulfilment = 'delivery' and v_part.delivery_mode = 'platform_riders'
       and v_part.rider_id is null then
      select q.rider_id into v_other_rider
        from order_parts q
        join status_steps ss on ss.flow_code = q.flow_code and ss.code = q.status_code
       where q.order_id = v_part.order_id
         and q.id <> p_part_id
         and q.rider_id is not null
         and not ss.is_terminal
       order by q.id
       limit 1;
      if v_other_rider is not null then
        update order_parts set rider_id = v_other_rider where id = p_part_id;
        -- the offer row rider_claim leaves for a bag it assigns (0109), so the
        -- dispatch figures count this bag as assigned when it went ready
        update dispatch_offers
           set rider_id = v_other_rider, offered_at = now(), answered_at = now()
         where part_id = p_part_id and answer = 'accepted';
        if not found then
          insert into dispatch_offers (part_id, rider_id, answer, answered_at)
          values (p_part_id, v_other_rider, 'accepted', now());
        end if;
        insert into audit_log (actor_id, action, table_name, row_id, diff)
        values (p_actor, 'vendor_second_bag', 'order_parts', p_part_id::text,
                jsonb_build_object('order_id', v_part.order_id,
                                   'rider_id', v_other_rider));
        insert into notifications (user_id, order_id, part_id, type, text_key)
        values (v_other_rider, v_part.order_id, p_part_id, 'rider_second_bag',
                'status.rider_second_bag');
      end if;
    end if;
  else
    -- collected, picked_up, on_the_way, delivered: one step, one event
    insert into order_events (order_id, part_id, status_code, actor_id, actor_role, meta)
    values (v_part.order_id, p_part_id, p_action, p_actor, p_actor_role, p_meta);
  end if;
end $$;

comment on function order_part_advance(uuid, text, int, uuid, text, jsonb) is
  'The one way a vendor-side step is written: vendor_order_action after its guard, and the automatic confirmation after its own (0315). Internal.';

-- vendor_order_action, unchanged in everything it answers: the same guard, the
-- same refusals, the same card back. The body it carried is order_part_advance.
create or replace function vendor_order_action(
  p_part_id uuid, p_action text, p_prep_min int default null)
returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_part order_parts%rowtype;
begin
  if v_uid is null then
    raise exception 'vendor_order:not_signed_in' using errcode = 'P0001';
  end if;
  -- an unknown part and someone else's part answer alike: no id probing
  select * into v_part from order_parts where id = p_part_id;
  if not found or v_part.is_held or not is_vendor_member(v_part.vendor_id) then
    raise exception 'vendor_order:not_your_order' using errcode = 'P0001';
  end if;
  perform order_part_advance(p_part_id, p_action, p_prep_min, v_uid, 'vendor_staff', null);
  return vendor_card_json(p_part_id);
end $$;

revoke execute on function order_part_advance(uuid, text, int, uuid, text, jsonb) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function order_part_advance(uuid, text, int, uuid, text, jsonb) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function order_part_advance(uuid, text, int, uuid, text, jsonb) from authenticated;
  end if;
end $grants$;

-- The automatic confirmation: a delivery part of a shop with the flag on, at the
-- moment the placing transaction commits.
create or replace function auto_confirm_part() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_part order_parts%rowtype;
  v_meta jsonb := jsonb_build_object('source', 'auto_confirm');
begin
  select * into v_part from order_parts where id = new.id;
  -- the part is gone again (the placing transaction rolled it back or deleted
  -- it): nothing to move
  if not found then
    return null;
  end if;
  if v_part.fulfilment <> 'delivery' or v_part.is_held then
    return null;
  end if;
  if not exists (select 1 from vendors v where v.id = v_part.vendor_id and v.auto_confirm) then
    return null;
  end if;

  -- A refusal here must never take the customer's order down with it. This runs
  -- at commit, so an exception raised now would abort the placement that has
  -- already been accepted and answered - and the one thing that can change under
  -- it is a row 0026 reads, status_steps.set_by_roles, which an admin can edit.
  -- A shop whose flag cannot be honoured is left waiting for the shop, the way it
  -- was before the flag, and the failure is on the trail.
  begin
    if v_part.status_code = 'placed' then
      perform order_part_advance(v_part.id, 'accept', null, null, 'system',
                                 v_meta || jsonb_build_object('auto_accepted', true));
      select * into v_part from order_parts where id = new.id;
    end if;
    if v_part.status_code in ('accepted', 'preparing') then
      perform order_part_advance(v_part.id, 'ready', null, null, 'system',
                                 v_meta || jsonb_build_object('auto_ready', true));
    end if;
  exception when others then
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (null, 'auto_confirm_failed', 'order_parts', new.id::text,
            jsonb_build_object('sqlstate', sqlstate, 'message', sqlerrm,
                               'order_id', v_part.order_id));
  end;
  return null;
end $$;

drop trigger if exists order_parts_auto_confirm on order_parts;
create constraint trigger order_parts_auto_confirm
  after insert on order_parts
  deferrable initially deferred
  for each row
  execute function auto_confirm_part();

-- And the same step when a hold is released. A held part is skipped above, and
-- 0198's release only auto-accepts parts with nothing to prepare, so without this
-- a food order released from a hold would sit at placed for good at a shop that
-- by definition cannot move it - the case the flag exists for. Deferred for the
-- same reason: 0198 writes its own acceptance first and this must read the part
-- after it.
drop trigger if exists order_parts_auto_confirm_released on order_parts;
create constraint trigger order_parts_auto_confirm_released
  after update of is_held on order_parts
  deferrable initially deferred
  for each row
  execute function auto_confirm_part();

revoke execute on function auto_confirm_part() from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function auto_confirm_part() from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    revoke execute on function auto_confirm_part() from authenticated;
  end if;
end $grants$;
