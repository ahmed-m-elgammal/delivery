-- 0042: the vendor dashboard writes opening hours and closures.
--
-- Where hours live is already decided by the reads: vendor_is_open (0034) and
-- catalog_vendor_cards (0034) read branch_hours per branch, per weekday, and
-- place_order (0035) enforces the same function. Scheduled orders validate a
-- slot against those same rows. A per-vendor "hours" column would need a second
-- definition of open, and the two would drift the first time one side changed;
-- so the vendor row gets no hours, and this migration only adds the write path
-- to the tables that are already read.
--
-- Why functions and not insert/update/delete policies: replacing a week is a
-- delete plus an insert that must happen together, and the client should not be
-- able to leave a branch half-written (a deleted week and no new one) or to
-- write a row it cannot see. One security definer function owns the whole
-- replacement, checks every row before it deletes anything, and checks the
-- caller against the branch's vendor. Clients keep read access to their own
-- hours through branch_hours_read / branch_closures_read (0017).
--
-- Weekday numbering is 0 = Sunday, the contract 0034 reads and the dashboard
-- must write (docs/decisions-log.md, 0034 vendor cards).
--
-- Errors are P0001 with the message 'set_branch_hours:<code>' or
-- 'branch_closure:<code>' so the dashboard maps the code to a localized line,
-- never to server text:
--   not_signed_in, branch_not_found, not_your_branch, invalid_hours,
--   too_many_rows, duplicate_row
--   closure_not_found, invalid_window, closure_too_long, invalid_reason,
--   too_many_closures
--
-- branch_closures.reason was created as text in 0003, but schema-v1 section 2
-- stores it as jsonb in both languages like vendor_branches.name (Ali 54280626)
-- and the dashboard writes the vendor's own words in Arabic and English. The
-- column is converted here, keeping any existing text as a JSON string, so the
-- table matches the doc it was built from.

alter table branch_closures
  alter column reason type jsonb
  using (case when reason is null then null else to_jsonb(reason) end);

create or replace function set_branch_hours(p_branch_id uuid, p_hours jsonb)
returns int
language plpgsql security definer set search_path = public as $$
declare
  v_vendor uuid;
  v_row jsonb;
  v_weekday int;
  v_opens time;
  v_closes time;
  v_count int;
begin
  if (select auth.uid()) is null then
    raise exception 'set_branch_hours:not_signed_in' using errcode = 'P0001';
  end if;

  -- lock the branch so two saves of the same week run one after the other
  -- instead of one deleting what the other just inserted
  select vendor_id into v_vendor from vendor_branches where id = p_branch_id for update;
  if not found then
    raise exception 'set_branch_hours:branch_not_found' using errcode = 'P0001';
  end if;
  if not is_vendor_member(v_vendor) then
    raise exception 'set_branch_hours:not_your_branch' using errcode = 'P0001';
  end if;

  if jsonb_typeof(p_hours) is distinct from 'array' then
    raise exception 'set_branch_hours:invalid_hours' using errcode = 'P0001';
  end if;
  -- seven days with up to six shifts each is the most a week can hold here
  if jsonb_array_length(p_hours) > 42 then
    raise exception 'set_branch_hours:too_many_rows' using errcode = 'P0001';
  end if;

  -- check every row before anything is deleted, so a bad row leaves the week
  -- exactly as it was
  for v_row in select * from jsonb_array_elements(p_hours) loop
    if jsonb_typeof(v_row) is distinct from 'object' then
      raise exception 'set_branch_hours:invalid_hours' using errcode = 'P0001';
    end if;
    begin
      v_weekday := (v_row ->> 'weekday')::int;
    exception when others then
      raise exception 'set_branch_hours:invalid_hours' using errcode = 'P0001';
    end;
    if v_weekday is null or v_weekday < 0 or v_weekday > 6 then
      raise exception 'set_branch_hours:invalid_hours' using errcode = 'P0001';
    end if;
    begin
      v_opens := (v_row ->> 'opens')::time;
      v_closes := (v_row ->> 'closes')::time;
    exception when others then
      raise exception 'set_branch_hours:invalid_hours' using errcode = 'P0001';
    end;
    if v_opens is null or v_closes is null then
      raise exception 'set_branch_hours:invalid_hours' using errcode = 'P0001';
    end if;
  end loop;

  -- a week cannot hold the same opening twice: the primary key says so, and a
  -- duplicate is a client bug worth naming rather than a raw 23505
  if exists (
    select 1 from jsonb_array_elements(p_hours) r
     group by (r ->> 'weekday'), (r ->> 'opens')::time
    having count(*) > 1
  ) then
    raise exception 'set_branch_hours:duplicate_row' using errcode = 'P0001';
  end if;

  delete from branch_hours where branch_id = p_branch_id;
  insert into branch_hours (branch_id, weekday, opens, closes)
    select p_branch_id,
           (r ->> 'weekday')::int,
           (r ->> 'opens')::time,
           (r ->> 'closes')::time
      from jsonb_array_elements(p_hours) r;
  get diagnostics v_count = row_count;
  return v_count;
end $$;

-- A closure always has a start and an end. A boolean "closed" would need
-- somebody to remember to switch it back, and a branch left closed by a
-- forgotten switch is an order the customer cannot place.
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

  select count(*) into v_count from branch_closures where branch_id = p_branch_id;
  if v_count >= 200 then
    raise exception 'branch_closure:too_many_closures' using errcode = 'P0001';
  end if;

  insert into branch_closures (branch_id, starts_at, ends_at, reason)
    values (p_branch_id, p_starts_at, p_ends_at, p_reason)
    returning id into v_id;
  return v_id;
end $$;

create or replace function remove_branch_closure(p_closure_id uuid)
returns boolean
language plpgsql security definer set search_path = public as $$
declare
  v_vendor uuid;
begin
  if (select auth.uid()) is null then
    raise exception 'branch_closure:not_signed_in' using errcode = 'P0001';
  end if;

  select b.vendor_id into v_vendor
    from branch_closures c join vendor_branches b on b.id = c.branch_id
   where c.id = p_closure_id;
  if not found then
    raise exception 'branch_closure:closure_not_found' using errcode = 'P0001';
  end if;
  if not is_vendor_member(v_vendor) then
    raise exception 'branch_closure:not_your_branch' using errcode = 'P0001';
  end if;

  delete from branch_closures where id = p_closure_id;
  return found;
end $$;

revoke execute on function set_branch_hours(uuid, jsonb) from public;
grant execute on function set_branch_hours(uuid, jsonb) to authenticated;
revoke execute on function add_branch_closure(uuid, timestamptz, timestamptz, jsonb) from public;
grant execute on function add_branch_closure(uuid, timestamptz, timestamptz, jsonb) to authenticated;
revoke execute on function remove_branch_closure(uuid) from public;
grant execute on function remove_branch_closure(uuid) to authenticated;
