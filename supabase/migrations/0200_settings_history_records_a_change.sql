-- 0200: the settings trail records a change, and names the session that made it.
--
-- Two holes in log_settings_change (0010:38-47), the trigger that writes
-- settings_history - the record of who moved the commission, the delivery fee
-- and the service area, the settings that price every order.
--
-- 1. It fires on every UPDATE of settings and never compares the value, so a
--    save that leaves a setting as it was still writes a history row whose
--    old_value and new_value are identical. The trail then reports a change that
--    did not happen, and the admin reading it cannot tell it apart from a real
--    one. update_settings (0049) already skips an unchanged pair, but nothing
--    else that touches the table does, and the trigger is the one place every
--    writer goes through.
--
-- 2. changed_by is copied from settings.updated_by, so a write that does not set
--    that column records a null actor. The audit page shows a null actor as
--    "Unknown admin", which is what a settings change with nobody behind it
--    reads as forever. Where the row does not name an actor, the session that
--    made the write is the actor, and auth.uid() is that session.
--
-- The trigger stays a plain (invoker) trigger: it writes settings_history as the
-- caller, exactly as before.

create or replace function log_settings_change() returns trigger
language plpgsql as $$
begin
  -- a save that leaves the value as it was is not a change
  if tg_op = 'UPDATE' then
    if old.value is not distinct from new.value then
      return new;
    end if;
  end if;
  insert into settings_history (key, old_value, new_value, changed_by)
  values (coalesce(old.key, new.key), old.value, new.value,
          coalesce(new.updated_by, auth.uid()));
  return coalesce(old, new);
end;
$$;

comment on function log_settings_change() is
  'Record a settings change in settings_history: only when the value actually changed, naming the row''s updated_by or else the session that made the write (0200).';
