-- RED PROOF ONLY, temporary. Replaces rider_claim with a version whose deciding
-- UPDATE no longer requires the bag to be waiting, so a bag another rider just
-- took still matches and the second claim overwrites the first. A new migration
-- number is needed because the applier refuses to re-apply a changed file that
-- marketak-test has already recorded. Not for merging.
create or replace function rider_claim(p_order_id uuid) returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_cap int := greatest(1, coalesce(setting_num('rider_max_active_claims'), 1)::int);
  v_expected int;
  v_taken int;
  v_part uuid;
  v_parts uuid[];
begin
  if v_uid is null then
    raise exception 'rider_order:not_signed_in' using errcode = 'P0001';
  end if;
  if not has_role('rider') then
    raise exception 'rider_order:not_a_rider' using errcode = 'P0001';
  end if;
  if not exists (
    select 1 from riders r where r.user_id = v_uid and r.vendor_id is null and r.is_online) then
    if exists (select 1 from riders r where r.user_id = v_uid and r.vendor_id is not null) then
      raise exception 'rider_order:vendor_rider' using errcode = 'P0001';
    end if;
    raise exception 'rider_order:not_online' using errcode = 'P0001';
  end if;

  -- One claim at a time per rider, before any row lock, so the cap cannot be
  -- spent twice by two claims landing together. Nothing is held under it.
  perform pg_advisory_xact_lock(hashtextextended('rider_claim:' || v_uid::text, 0));

  -- A read, only so a taken order answers already_taken rather than
  -- too_many_active when the caller is also at the cap. It decides nothing:
  -- the UPDATE below is the decision.
  if not exists (
    select 1 from order_parts p
     where p.order_id = p_order_id
       and part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                  p.rider_id, p.is_held)
       and not exists (select 1 from order_parts q
                        where q.order_id = p.order_id and q.rider_id is not null
                          and q.rider_id <> v_uid)) then
    raise exception 'rider_order:already_taken' using errcode = 'P0001';
  end if;
  if rider_active_claim_count(v_uid) >= v_cap then
    raise exception 'rider_order:too_many_active' using errcode = 'P0001';
  end if;

  -- lock order every writer here uses: the order row, then the parts
  perform 1 from orders where id = p_order_id for update;

  -- an order somebody else already carries a bag of is not claimable
  if exists (select 1 from order_parts q
              where q.order_id = p_order_id and q.rider_id is not null
                and q.rider_id <> v_uid) then
    raise exception 'rider_order:already_taken' using errcode = 'P0001';
  end if;

  -- the bags this claim must take; stable, the order row is locked
  select count(*) into v_expected from order_parts p
   where p.order_id = p_order_id
     and part_waiting_for_rider(p.fulfilment, p.delivery_mode, p.status_code,
                                p.rider_id, p.is_held);

  -- the claim: every waiting bag in one statement. A bag taken a microsecond
  -- ago matches nothing, so the count comes up short and the claim is refused.
  with taken as (
    update order_parts p
       set rider_id = v_uid
     where p.order_id = p_order_id
    returning p.id
  )
  select count(*), array_agg(t.id order by t.id) into v_taken, v_parts from taken t;
  if v_taken = 0 or v_taken <> v_expected then
    raise exception 'rider_order:already_taken' using errcode = 'P0001';
  end if;

  -- the same offer row per bag that admin_assign_rider leaves (0053)
  foreach v_part in array v_parts loop
    update dispatch_offers
       set rider_id = v_uid, offered_at = now(), answered_at = now()
     where part_id = v_part and answer = 'accepted';
    if not found then
      insert into dispatch_offers (part_id, rider_id, answer, answered_at)
      values (v_part, v_uid, 'accepted', now());
    end if;
    insert into audit_log (actor_id, action, table_name, row_id, diff)
    values (v_uid, 'rider_claim', 'order_parts', v_part::text,
            jsonb_build_object('order_id', p_order_id));
  end loop;

  -- the parts changed, not the order row: touch it so Realtime tells every board
  update orders set updated_at = now() where id = p_order_id;

  return jsonb_build_object(
    'order_id', p_order_id,
    'parts', (select jsonb_agg(rider_card_json(x) order by x) from unnest(v_parts) x));
end;
$$;

drop policy if exists order_parts_rider_pool on order_parts;
create policy order_parts_rider_pool on order_parts for select using (
  part_waiting_for_rider(fulfilment, delivery_mode, status_code, rider_id, is_held)
  and (select has_role('rider'))
);

-- the cap is a setting: raise it from the dashboard, no migration
insert into settings (key, value, description) values
  ('rider_max_active_claims', '1'::jsonb,
   'Open orders one rider may hold at once (default 1: each is cash in hand)')
on conflict (key) do nothing;
insert into setting_rules (key, kind, min_value, max_value, options, nullable) values
  ('rider_max_active_claims', 'int', 1, 10, null, false)
on conflict (key) do nothing;

revoke execute on function rider_pool_card_json(uuid) from public, anon;
revoke execute on function rider_pool() from public, anon;
revoke execute on function rider_claim(uuid) from public, anon;
revoke execute on function rider_active_claim_count(uuid) from public, anon;
grant execute on function rider_pool() to authenticated;
grant execute on function rider_claim(uuid) to authenticated;
-- a policy predicate runs with the caller's privileges; 0102 granted this
-- function to nobody, so without this a rider selecting a part gets
-- "permission denied for function"
grant execute on function part_waiting_for_rider(text, text, text, uuid, boolean)
  to authenticated;
