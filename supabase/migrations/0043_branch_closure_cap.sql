-- 0043: the closure cap is a setting, and the week is replaced atomically.
--
-- Two things from the review of 0042:
--
-- 1. How many closures a branch may keep is a business value, not a constant
--    (AGENTS.md rule 5). It moves into settings as max_branch_closures, read on
--    every call, so Ali can change it without a migration. The default stays
--    200, which is what 0042 shipped.
--
-- 2. The pre-check in set_branch_hours validates every row before the delete,
--    but a failure can still happen during the insert (a constraint added
--    later, a trigger, a value the check did not anticipate). The whole call is
--    one statement in one transaction, so the delete rolls back with it; the
--    test in 036 proves it by making the insert fail on purpose.
--
-- add_branch_closure is replaced whole here rather than edited in 0042, which
-- is merged. Same signature, same error codes.

insert into settings (key, value, description)
values ('max_branch_closures', '200'::jsonb,
        'Most closures one branch can keep at the same time')
on conflict (key) do nothing;

create or replace function add_branch_closure(
  p_branch_id uuid,
  p_starts_at timestamptz,
  p_ends_at timestamptz,
  p_reason jsonb default null
) returns uuid
language plpgsql security definer set search_path = public as $$
declare
  v_vendor uuid;
  v_id uuid;
  v_count int;
  v_cap int;
begin
  if (select auth.uid()) is null then
    raise exception 'branch_closure:not_signed_in' using errcode = 'P0001';
  end if;

  select vendor_id into v_vendor from vendor_branches where id = p_branch_id;
  if not found then
    raise exception 'branch_closure:branch_not_found' using errcode = 'P0001';
  end if;
  if not is_vendor_member(v_vendor) then
    raise exception 'branch_closure:not_your_branch' using errcode = 'P0001';
  end if;

  if p_starts_at is null or p_ends_at is null or p_ends_at <= p_starts_at then
    raise exception 'branch_closure:invalid_window' using errcode = 'P0001';
  end if;
  -- a closure is a holiday or a one-off, not an open-ended suspension; a year
  -- is the most one row may cover
  if p_ends_at > p_starts_at + interval '366 days' then
    raise exception 'branch_closure:closure_too_long' using errcode = 'P0001';
  end if;
  if p_reason is not null and jsonb_typeof(p_reason) is distinct from 'object' then
    raise exception 'branch_closure:invalid_reason' using errcode = 'P0001';
  end if;

  -- the cap is a setting (AGENTS.md rule 5); a missing row falls back to what
  -- 0042 shipped so a fresh database cannot be left with no limit at all
  select coalesce((value #>> '{}')::int, 200) into v_cap
    from settings where key = 'max_branch_closures';
  v_cap := coalesce(v_cap, 200);

  select count(*) into v_count from branch_closures where branch_id = p_branch_id;
  if v_count >= v_cap then
    raise exception 'branch_closure:too_many_closures' using errcode = 'P0001';
  end if;

  insert into branch_closures (branch_id, starts_at, ends_at, reason)
    values (p_branch_id, p_starts_at, p_ends_at, p_reason)
    returning id into v_id;
  return v_id;
end $$;

revoke execute on function add_branch_closure(uuid, timestamptz, timestamptz, jsonb) from public;
grant execute on function add_branch_closure(uuid, timestamptz, timestamptz, jsonb) to authenticated;
