-- 0198: an admin releases a held order, and it becomes the order that would
-- have been placed had the customer not been flagged.
--
-- place_order sets needs_confirmation_call for a flagged customer (Q27), and
-- 0025's trigger holds every part of that order: is_held hides it from the
-- vendor board (0058:100,106), from the vendor's own reads of parts and items
-- (0025) and from the stuck list (0129:103). Nothing in the product wrote
-- orders.call_confirmed_at, so a held order could only ever be cancelled. This
-- is the release, and it is the only writer.
--
-- Three writes, one transaction:
--   1. orders.call_confirmed_at and call_confirmed_by. The 0025 AFTER trigger
--      (orders_sync_hold_flags) un-holds every part from that update, so
--      nothing here touches is_held.
--   2. the acceptance a part with nothing to prepare would have been given at
--      placement - 0166:308-314 skips it for a held part - written with
--      actor_role 'system' and meta.source 'admin_confirm_order', so a released
--      order is indistinguishable from one that was never held, the timeline
--      can still say the acceptance came from a release rather than from the
--      shop, and the customer keeps the cancel window a system acceptance
--      leaves open (0120:63-69).
--   3. an audit_log row: who released it, when, and how many parts moved.
--
-- Errors are P0001 with 'admin_orders:<code>': not_signed_in, not_admin,
-- order_not_found, already_confirmed, nothing_to_release, note_too_long.

alter table orders
  add column if not exists call_confirmed_by uuid references users (id);
comment on column orders.call_confirmed_by is
  'Who released the hold on a flagged customer''s order (0198). Null when the order was never held, or nothing has released it yet.';

create or replace function admin_confirm_order(
  p_order_id uuid,
  p_note text default null
) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_orders_guard();
  v_order orders%rowtype;
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_auto int := 0;
begin
  if length(v_note) > 200 then
    raise exception using errcode = 'P0001', message = 'admin_orders:note_too_long';
  end if;

  select * into v_order from orders where id = p_order_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_orders:order_not_found';
  end if;
  if v_order.call_confirmed_at is not null then
    raise exception using errcode = 'P0001', message = 'admin_orders:already_confirmed';
  end if;
  if not v_order.needs_confirmation_call then
    raise exception using errcode = 'P0001', message = 'admin_orders:nothing_to_release';
  end if;

  update orders
     set call_confirmed_at = now(), call_confirmed_by = v_uid
   where id = p_order_id;

  -- the parts are un-held by orders_sync_hold_flags (0025) as that update
  -- lands, so a part selected here is one the vendor will see
  insert into order_events (order_id, part_id, status_code, actor_id, actor_role, meta)
  select p.order_id, p.id, 'accepted', null, 'system',
         jsonb_build_object('source', 'admin_confirm_order',
                            'auto_accepted', true,
                            'reason', 'no_preparation_item',
                            'released_by', v_uid)
    from order_parts p
   where p.order_id = p_order_id
     and p.status_code = 'placed'
     and not p.is_held
     and not exists (
       select 1 from order_items oi
         join items i on i.id = oi.item_id
        where oi.part_id = p.id and coalesce(i.needs_preparation, true));
  get diagnostics v_auto = row_count;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_confirm_order', 'orders', p_order_id::text,
          jsonb_build_object('note', v_note,
                             'released_by', v_uid,
                             'parts_auto_accepted', v_auto));

  return admin_order_json(p_order_id);
end $$;

revoke execute on function admin_confirm_order(uuid, text) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function admin_confirm_order(uuid, text) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function admin_confirm_order(uuid, text) to authenticated;
  end if;
end $grants$;
