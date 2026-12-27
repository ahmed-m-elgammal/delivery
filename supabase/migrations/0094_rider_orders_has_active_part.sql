-- 0094: rider_orders says whether the server counts a part as unfinished.
--
-- rider_orders already runs rider_has_active_part's exact predicate (0090:60-68)
-- over the caller's parts and then throws the answer away: it keeps only the
-- parts that also pass rider_card_json's narrowing - platform delivery, not
-- held, approved role. So a rider can have a part the server counts as active
-- and the list cannot show: a held part (0019 keeps those off the list on
-- purpose, for PII), a part switched to vendor-rider mode, or a part held by a
-- role that was just revoked.
--
-- The rider then sees an empty list, taps Offline, and gets rider:active_part
-- from set_rider_online (0090:75-77) with nothing on screen to point at. The
-- same predicate guards request_my_account_deletion (0090:136) and the log-out
-- block, so the mismatch shows up three times.
--
-- The three ways out, and why this one:
--   * widen rider_orders to include held parts - leaks customer data on held
--     orders, which 0019 exists to prevent;
--   * narrow the server guard to the list's predicate - changes a shipped
--     refusal to match a client convenience, and the guard is right;
--   * tell the client the server's answer. One boolean, no new query, no new
--     policy, and the refusal stays exactly as strict as it is.
--
-- A client that does not receive the field must read it as "don't know", not
-- as false: an older server is the only case where it is absent, and there the
-- old behaviour plus the server's own refusal is the correct fallback.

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
