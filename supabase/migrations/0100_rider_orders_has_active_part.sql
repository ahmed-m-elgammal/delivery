-- 0100: rider_orders tells the client whether the server counts a part as unfinished.
--
-- This is a duplicate, and it says so plainly. #414 carries the same change as
-- 0094_rider_orders_has_active_part.sql, but #414 is a draft with an unfinished
-- 0093 and wave 1 is not waiting behind it. This branch has to be self-contained
-- and green: a test that asserts the field is red on this branch without it.
--
-- The function body below is copied character for character from 0094 as it
-- stands on origin/rider-card-fee-flag at 3c07b2b (blob 72ff1a0), so whichever
-- of the two files applies last leaves the same definition behind. 0100 only
-- redefines rider_orders. rider_has_active_part is not redefined here: 0090
-- already defines it, and this file calls it exactly as 0094 does.
--
-- What it fixes: rider_orders runs rider_has_active_part's predicate and then
-- keeps only the parts rider_card_json can show, so a held part or a part on a
-- vendor's own rider leaves the rider with an empty list while set_rider_online
-- (0090) and request_my_account_deletion (0090) still refuse with
-- rider:active_part. The client needs the server's own answer to explain it.

create or replace function rider_orders() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null then
    raise exception 'rider_order:not_signed_in' using errcode = 'P0001';
  end if;
  if not exists (select 1 from user_roles ur where ur.user_id = v_uid
                  and ur.role = 'rider' and ur.status = 'approved') then
    raise exception 'rider_order:not_a_rider' using errcode = 'P0001';
  end if;
  return jsonb_build_object(
    'orders', coalesce((
      select jsonb_agg(rider_card_json(p.id) order by p.ready_at nulls last, p.created_at, p.id)
        from order_parts p
        join status_steps ss on ss.flow_code = p.flow_code and ss.code = p.status_code
       where p.rider_id = v_uid and not ss.is_terminal
         and rider_card_json(p.id) is not null), '[]'::jsonb),
    'has_active_part', rider_has_active_part(v_uid),
    'server_time', now());
end;
$$;
