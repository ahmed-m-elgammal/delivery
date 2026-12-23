-- 0311: the refund trigger names the part its event is about.
--
-- 0306 asks for the whole order when a part dies. That is faster and it is
-- wrong: 291 shows a part refused before the customer paid, whose share belongs
-- to the cancellation that follows rather than to the next part's refusal. With
-- the whole-order call that run paid 180000 where the test expects 110000, and
-- CI said so.
--
-- 0306's own text stays as it landed, so the correction comes here. The trigger
-- keeps its name and keeps pointing at this function; only the body changes,
-- back to the part the event names - which is 0299's body, unchanged.
create or replace function balance_order_refund_on_event() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if new.status_code in ('rejected', 'cancelled', 'refused') then
    -- the part is the key, so each dead part is credited once and a replay of
    -- the same event credits nothing
    perform balance_order_refunds_itself(new.order_id, new.part_id);
  end if;
  return new;
end $$;
