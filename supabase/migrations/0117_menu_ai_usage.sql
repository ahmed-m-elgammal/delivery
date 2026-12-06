-- 0117: a vendor's Workers AI spend, reserved before the model is called.
--
-- The free allowance is 10,000 neurons a day for the whole account, and a single
-- dense menu page can cost about 360 of them. One runaway loop on one vendor's
-- account can spend the day's allowance for everyone, and the first anyone knows
-- is a bill or a dead button. This table is the gate's ledger.
--
-- Reserve, then refine, never check-then-spend:
--
--   menu_ai_reserve  adds the operation's worst case to the vendor's row for the
--                    UTC day and refuses if that would pass the ceiling. It is
--                    one statement, and the ON CONFLICT DO UPDATE takes the row
--                    lock, so two requests in the same second cannot both see
--                    room and both pass. A refusal happens before the model is
--                    called, so nothing has been spent.
--   menu_ai_refine   replaces the reservation with what the call actually cost,
--                    once it is known. If this never runs, the worst case stands,
--                    which over-counts on purpose: an over-count costs a vendor
--                    one refused page, an under-count costs a surprise bill.
--
-- Numbers are neurons, the unit Cloudflare publishes rates in (31,876 per M input
-- tokens and 50,488 per M output tokens for mistral-small-3.1-24b, at
-- developers.cloudflare.com/workers-ai/platform/pricing/). They are computed from
-- published rates times measured tokens, so this ledger is a model of the bill,
-- not the bill itself.
--
-- Costed today: 6.51 neurons for one translated line, 120 for one typical photo
-- (22-30 printed rows), and 360 for the worst dense page (three strip passes).
-- The ceiling lives in the worker's wrangler.toml vars, not here, so it moves
-- when the first real bill arrives without a migration.

create table if not exists menu_ai_usage (
  account_id uuid not null,
  day date not null,
  -- what the day is on the hook for: reservations for calls in flight plus the
  -- measured cost of calls that have finished
  reserved_neurons numeric(14, 3) not null default 0,
  -- what finished calls actually cost, kept apart so a real bill can be checked
  -- against the model
  spent_neurons numeric(14, 3) not null default 0,
  operations integer not null default 0,
  updated_at timestamptz not null default now(),
  primary key (account_id, day),
  constraint menu_ai_usage_non_negative check (reserved_neurons >= 0 and spent_neurons >= 0)
);

comment on table menu_ai_usage is
  'Workers AI neurons per vendor account per UTC day. reserved_neurons is the day''s exposure; spent_neurons is what finished calls cost.';

alter table menu_ai_usage enable row level security;

-- No client writes this. A vendor may read their own row and nobody else's.
drop policy if exists menu_ai_usage_read_own on menu_ai_usage;
create policy menu_ai_usage_read_own on menu_ai_usage
  for select to authenticated
  using (account_id = auth.uid());

-- The API roles can reach every table (007z), and row level security is what
-- keeps the rows apart: the policy above is the only one, and it is `to
-- authenticated`, so anon reads nothing even though it holds the grant.
revoke all on menu_ai_usage from anon, authenticated;
grant select on menu_ai_usage to anon, authenticated, service_role;

-- Reserve the worst case for one operation. Returns allowed and the day's
-- exposure after the attempt (unchanged when refused).
create or replace function menu_ai_reserve(
  p_account uuid,
  p_day date,
  p_worst_neurons numeric,
  p_ceiling_neurons numeric
) returns table (allowed boolean, reserved numeric)
language plpgsql
security definer
set search_path = public
as $$
declare
  v_reserved numeric;
begin
  -- A vendor may only reserve against their own account. The gateway calls this
  -- with the vendor's own token, so auth.uid() is the vendor; the service role
  -- is allowed through for tests and for operator tooling.
  if current_user <> 'service_role' and (auth.uid() is null or auth.uid() <> p_account) then
    raise exception 'not your account' using errcode = '42501';
  end if;
  if p_worst_neurons < 0 or p_ceiling_neurons <= 0 then
    raise exception 'a reservation needs a non-negative worst case and a positive ceiling'
      using errcode = '22023';
  end if;

  insert into menu_ai_usage as usage (account_id, day, reserved_neurons, operations)
  -- the ceiling is checked on the way in as well: a first operation bigger than
  -- the whole day must be refused, not inserted
  select p_account, p_day, p_worst_neurons, 1
   where p_worst_neurons <= p_ceiling_neurons
  on conflict (account_id, day) do update
     set reserved_neurons = usage.reserved_neurons + p_worst_neurons,
         operations = usage.operations + 1,
         updated_at = now()
   where usage.reserved_neurons + p_worst_neurons <= p_ceiling_neurons
  returning usage.reserved_neurons into v_reserved;

  if found then
    return query select true, v_reserved;
    return;
  end if;

  select usage.reserved_neurons into v_reserved
    from menu_ai_usage usage
   where usage.account_id = p_account and usage.day = p_day;
  return query select false, coalesce(v_reserved, 0);
end;
$$;

-- Replace a reservation with what the call actually cost.
create or replace function menu_ai_refine(
  p_account uuid,
  p_day date,
  p_reserved_neurons numeric,
  p_actual_neurons numeric
) returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if current_user <> 'service_role' and (auth.uid() is null or auth.uid() <> p_account) then
    raise exception 'not your account' using errcode = '42501';
  end if;
  if p_reserved_neurons < 0 or p_actual_neurons < 0 then
    raise exception 'a refinement needs non-negative numbers' using errcode = '22023';
  end if;

  update menu_ai_usage
     set reserved_neurons = greatest(reserved_neurons - p_reserved_neurons + p_actual_neurons, 0),
         spent_neurons = spent_neurons + p_actual_neurons,
         updated_at = now()
   where account_id = p_account and day = p_day;
end;
$$;

revoke all on function menu_ai_reserve(uuid, date, numeric, numeric) from anon;
revoke all on function menu_ai_refine(uuid, date, numeric, numeric) from anon;
grant execute on function menu_ai_reserve(uuid, date, numeric, numeric) to authenticated;
grant execute on function menu_ai_refine(uuid, date, numeric, numeric) to authenticated;
