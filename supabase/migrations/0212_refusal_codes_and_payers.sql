-- 0212: what a refusal is, who may record one, and who pays which cost line.
--
-- Today a customer who refuses the food at the door leaves no record unless an
-- admin types one in (0065, 0106), and the rider's only move is to swipe
-- delivered, which writes cash_collected against him (0060, 0024). This
-- migration is the vocabulary and the money policy the outcome function (0213)
-- and the surfaces (0214) are built on. No behaviour changes here.
--
-- Four things, and one of them is a rule the spec already has.
--
-- 1. refusal_reasons: the fixed list. Nine reasons a customer refuses at the
--    door, plus theft, which is not a customer's reason at all: it is an admin
--    finding made after a delivery, and only an admin may pick it. `actors` is
--    the permission the brief asked for - "can a rider refuse" becomes a row,
--    not a missing screen. A reason nobody is allowed to pick cannot be
--    recorded, and a reason an actor may not pick is refused by the function.
--
-- 2. refusal_payers: the four accounts a cost can land on. Data, not an enum,
--    so the admin screen lists them with names instead of translating codes.
--
-- 3. refusal_payer_rules: the map, and it is an EXCEPTION table. rules-v1
--    section 7.1 and Q53 say the money follows the item and the cost line, not
--    the reason: returnable food (needs_preparation off) means the customer
--    owes the delivery fee only; non-returnable food means the customer owes
--    the food plus the fee and the platform pays the vendor in full; a mixed
--    cart splits per item; pickup and own-rider parts write nothing. That rule
--    is 0024:169-186 and it stays exactly where it is. A row here overrides one
--    (reason, cost line, item class) triple and nothing else, so one payer per
--    reason can never over- or under-charge a mixed cart. No rows = the spec.
--    The table ships EMPTY on purpose: the launch policy is Ali's answer to
--    "who eats the cost", and 0214 makes the rows editable from the dashboard.
--
-- 4. part_outcomes: one row per decision, and it is what fire-once hangs on.
--    The partial unique index below allows exactly one live outcome per part,
--    so a second actor gets a refusal instead of overwriting the first, and
--    ledger_entries.outcome_id records which decision wrote which money. The
--    old inference - "the refusal entries must already exist" (0024:155-163) -
--    breaks as soon as a payer or an override writes an adjustment row, so it
--    is replaced rather than extended.
--
-- The payer and the two amounts are stamped on the row when the decision is
-- made. vendor_card_json runs per card inside a jsonb_agg (0058:96-104), so a
-- ledger subquery there would be a query per card; a join on a unique index is
-- not.
--
-- Free text stays out of this table. The admin's note about a refusal can carry
-- customer details, and the customer reads their own outcome row (the policy at
-- the end), so the note goes to audit_log.diff where only an admin reads it.

-- The reasons, and who may pick each one. Rider and admin are on every door
-- reason: the rider is the one standing there, and the admin is on the board
-- when the rider reports it. The vendor gets the two a pickup counter sees.
-- Theft is admin only, because the rider it accuses cannot be the one to
-- record it.
create table refusal_reasons (
  code text primary key,
  name jsonb not null,
  actors text[] not null default '{rider,admin}',
  sort int not null default 0,
  created_at timestamptz not null default now(),
  check (actors <@ array['rider', 'admin', 'vendor', 'system']::text[]),
  check (array_length(actors, 1) >= 1)
);

insert into refusal_reasons (code, name, actors, sort) values
  ('wrong_item', '{"ar": "صنف غلط", "en": "Wrong item"}', '{rider,admin}', 10),
  ('missing_item', '{"ar": "صنف ناقص", "en": "Missing item"}', '{rider,admin}', 20),
  ('damaged', '{"ar": "الطلب تالف", "en": "Damaged"}', '{rider,admin}', 30),
  ('cold_or_not_as_described',
   '{"ar": "بارد أو مش زي الوصف", "en": "Cold or not as described"}',
   '{rider,admin}', 40),
  ('late_past_promise',
   '{"ar": "متأخر عن الميعاد", "en": "Late past the promise"}', '{rider,admin}', 50),
  ('changed_mind',
   '{"ar": "العميل غيّر رأيه", "en": "Customer changed their mind"}',
   '{rider,admin,vendor}', 60),
  ('no_answer_at_the_door',
   '{"ar": "العميل مردّش", "en": "No answer at the door"}',
   '{rider,admin,vendor}', 70),
  ('wrong_address',
   '{"ar": "العنوان غلط", "en": "Wrong address"}', '{rider,admin}', 80),
  ('rider_never_arrived',
   '{"ar": "المندوب مجاش", "en": "Rider never arrived"}', '{rider,admin}', 90),
  ('theft', '{"ar": "سرقة مثبتة", "en": "Proven theft"}', '{admin}', 100);

comment on column refusal_reasons.actors is
  'Which actors may record this reason: rider, admin, vendor or system. The outcome function reads it; a reason nobody may pick cannot be recorded.';

create table refusal_payers (
  code text primary key,
  name jsonb not null,
  sort int not null default 0
);

insert into refusal_payers (code, name, sort) values
  ('customer', '{"ar": "العميل", "en": "Customer"}', 10),
  ('platform', '{"ar": "ماركتك", "en": "Marketak"}', 20),
  ('vendor', '{"ar": "المحل", "en": "Vendor"}', 30),
  ('rider', '{"ar": "المندوب", "en": "Rider"}', 40);

-- The map: exceptions only, keyed on reason plus cost line plus item class.
-- reason_code null means "any reason"; item_class 'any' means both classes.
-- Exact beats wildcard (the resolver in 0213 says so in one place).
create table refusal_payer_rules (
  id uuid primary key default gen_random_uuid(),
  reason_code text references refusal_reasons (code),
  cost_line text not null check (cost_line in ('delivery_fee', 'food')),
  item_class text not null default 'any'
    check (item_class in ('returnable', 'non_returnable', 'any')),
  payer text not null references refusal_payers (code),
  note text,
  updated_by uuid references users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique nulls not distinct (reason_code, cost_line, item_class)
);
create trigger refusal_payer_rules_updated_at before update on refusal_payer_rules
  for each row execute function set_updated_at();

comment on table refusal_payer_rules is
  'Exceptions to the item rule in 0024:169-186 (rules-v1 7.1, Q53). Empty means the spec: the customer owes the fee, plus the food when it is non-returnable and the vendor is paid in full. A row moves one (reason, cost line, item class) cost to another account. When a row puts the food on the platform, the money writer (0213) posts a platform refusal_food_due row beside the vendor''s, so the cost has a payer on the books; admin_revenue (0068) does not count that row, so a platform-borne refusal cost does not appear on the revenue screen. The platform''s row is NEGATIVE and the vendor''s POSITIVE, so summing refusal food across accounts nets to zero by design - a platform-borne cost has not vanished, it has been booked as a cost.';

alter table refusal_payer_rules enable row level security;
drop policy if exists refusal_payer_rules_admin on refusal_payer_rules;
create policy refusal_payer_rules_admin on refusal_payer_rules for select using (is_admin());

-- One decision per part, with the money decision stamped on it.
create table part_outcomes (
  id uuid primary key default gen_random_uuid(),
  part_id uuid not null references order_parts (id),
  order_id uuid not null references orders (id),
  outcome text not null check (outcome in ('refused', 'theft')),
  reason_code text not null references refusal_reasons (code),
  actor_id uuid references users (id),
  actor_role text not null
    check (actor_role in ('rider', 'admin', 'vendor', 'system')),
  -- the step the part was in when the decision was made; null for a money-only
  -- outcome, which writes no status event at all
  from_status text,
  -- what each cost line came to, and who bore it, as decided
  fee_piasters bigint not null default 0 check (fee_piasters >= 0),
  food_piasters bigint not null default 0 check (food_piasters >= 0),
  returnable_piasters bigint not null default 0 check (returnable_piasters >= 0),
  payer_fee text references refusal_payers (code),
  payer_food text references refusal_payers (code),
  payer_returnable text references refusal_payers (code),
  at timestamptz not null default now(),
  created_at timestamptz not null default now()
);

-- Exactly one outcome per part, full stop. This is the fire-once guarantee: a
-- second actor's insert fails here rather than adding a second set of ledger
-- rows.
--
-- It is a plain unique index and not a partial one over a "live" flag, on
-- purpose. A supersede shape - insert the replacement, then point the old row
-- at it - cannot be written against a partial unique index: the replacement is
-- live the moment it is inserted, so the index rejects it before the pointer
-- can move, and pointing the old row first fails the foreign key on a row that
-- does not exist yet. An admin's correction therefore updates this row in place
-- (0216) and the audit row carries what it was and what it became, which is the
-- record of the change rather than a second decision pretending to be history.
create unique index part_outcomes_one_live on part_outcomes (part_id);
create index part_outcomes_order_idx on part_outcomes (order_id, at desc);
create index part_outcomes_reason_idx on part_outcomes (reason_code, at desc);

comment on index part_outcomes_one_live is
  'One outcome row per part. An admin correction updates it in place and writes an audit row (0216), so there is never a second decision for the same part.';

-- The admin's list reads a Cairo day range on at, newest first (0215), and the
-- vendor board asks for today's decisions; without this the default 30-day
-- window is a seq scan once there is volume.
create index part_outcomes_at_idx on part_outcomes (at desc);
create index part_outcomes_part_idx on part_outcomes (part_id);

-- The ledger knows which decision wrote a row, so a correction can find its
-- own money and an override can reverse exactly that.
alter table ledger_entries add column outcome_id uuid references part_outcomes (id);
create index ledger_entries_outcome_idx on ledger_entries (outcome_id)
  where outcome_id is not null;

-- The refusal counter keeps its own row: 0016/0092 count refused orders from
-- it and admin_customers reads it. It gains the code so the flag and the
-- outcome say the same thing. `reason` stays for the rows written before this.
alter table refusals add column reason_code text references refusal_reasons (code);
alter table refusals add column outcome_id uuid references part_outcomes (id);

-- The part's own terminal step. 'cancelled' is {system, admin} in all three
-- flows (0005:34,44,51) and apply_order_event refuses any other role (0026:57-63),
-- so a rider's refusal would be rejected by the state machine. Widening
-- 'cancelled' would let any future rider or vendor path write a plain cancel,
-- so the refusal gets its own step and its own word. kind stays 'cancel', which
-- is what derive_order_status (0026:24-34), lost_piasters (0058) and the
-- cancelled-line readers already understand.
insert into status_steps
  (flow_code, code, position, set_by_roles, text_key, notifies, is_terminal, kind)
values
  ('delivery_platform', 'refused', 92, '{rider,admin,vendor,system}',
   'status.refused', true, true, 'cancel'),
  ('delivery_own_rider', 'refused', 92, '{rider,admin,vendor,system}',
   'status.refused', true, true, 'cancel'),
  ('pickup', 'refused', 92, '{rider,admin,vendor,system}',
   'status.refused', true, true, 'cancel')
on conflict (flow_code, code) do nothing;

-- The customer reads their own decision, and only through this row: the reason
-- code, the two amounts and who bore them, never the admin's note.
alter table part_outcomes enable row level security;
drop policy if exists part_outcomes_customer_read on part_outcomes;
create policy part_outcomes_customer_read on part_outcomes for select
  using (exists (select 1 from orders o
                  where o.id = part_outcomes.order_id
                    and o.customer_id = (select auth.uid()))
         or is_admin());

-- The map lookup: exact reason before any-reason, exact item class before any.
-- No row anywhere means null, and the caller falls back to the item rule.
create or replace function refusal_payer_for(
  p_reason text, p_cost_line text, p_item_class text
) returns text
language sql stable security definer set search_path = public, pg_temp as $$
  select r.payer
    from refusal_payer_rules r
   where r.cost_line = p_cost_line
     and (r.reason_code = p_reason or r.reason_code is null)
     and (r.item_class = p_item_class or r.item_class = 'any')
   order by (r.reason_code is not null) desc, (r.item_class <> 'any') desc
   limit 1
$$;

comment on function refusal_payer_for(text, text, text) is
  'Who bears one cost line of a refusal: the exact rule for the reason and item class, else the any-reason or any-class rule, else null and the item rule applies (0024:169-186).';

-- The food on one part, split the way the money rule splits it: items that
-- need preparation are non-returnable, the rest go back to the vendor. An item
-- row that has gone is treated as non-returnable, as 0024 does.
create or replace function refusal_food_piasters(p_part_id uuid, p_non_returnable boolean)
returns bigint
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(sum(coalesce(i.final_total, i.line_total)), 0)
    from order_items i
   where i.part_id = p_part_id
     and i.cancelled_at is null
     and coalesce((select needs_preparation from items where id = i.item_id), true)
         = p_non_returnable
$$;

revoke all on table part_outcomes from anon, authenticated;
grant select on table part_outcomes to authenticated;
revoke all on table refusal_reasons from anon, authenticated;
grant select on table refusal_reasons to authenticated;
revoke all on table refusal_payers from anon, authenticated;
grant select on table refusal_payers to authenticated;

-- 5. The counter is written by the server, not by the caller.
--
-- update_refusal_flag (0016, 0092) updates users.refusal_count and is_flagged on
-- every refusals insert. The account-field guard (0018:7-17, 0039:105-115)
-- raises 'account-control fields are server-managed' for any caller who is not
-- an admin, and a rider recording a refusal is not an admin - so the insert
-- rolled back and a rider could not record a refusal at all.
--
-- The guard already has the shape the fix needs: it honours a transaction mark
-- that a server writer sets (0039:102-104). The mark is set here, the counter is
-- written, and the mark is put back exactly as it was, so it never outlives the
-- trigger and a caller cannot ride it to write refusal_count himself.
create or replace function update_refusal_flag() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_window int := coalesce(setting_num('refusal_window_days'), 90);
  v_flag_at int := coalesce(setting_num('refusal_flag_count'), 2);
  v_mark text := coalesce(current_setting('marketak.profile_writer', true), '');
  v_count int;
begin
  -- distinct orders, not refusal rows: see the header of 0092
  select count(distinct p.order_id) into v_count
    from refusals r join order_parts p on p.id = r.part_id
   where r.customer_id = new.customer_id
     and r.at >= now() - make_interval(days => v_window);
  perform set_config('marketak.profile_writer', 'on', true);
  update users
     set refusal_count = v_count,
         is_flagged = v_count >= v_flag_at
   where id = new.customer_id;
  perform set_config('marketak.profile_writer', v_mark, true);
  return new;
end;
$$;

-- 6. The two lookup tables are read-only to every client.
--
-- The default grants reach a new table in the public schema, and
-- refusal_payers decides who pays money. RLS on, a read policy for a signed-in
-- session, and no write policy at all, so only the definer functions write them
-- (a table with RLS on and no policy for a command denies that command).
alter table refusal_reasons enable row level security;
alter table refusal_payers enable row level security;
drop policy if exists refusal_reasons_read on refusal_reasons;
create policy refusal_reasons_read on refusal_reasons for select
  using ((select auth.uid()) is not null);
drop policy if exists refusal_payers_read on refusal_payers;
create policy refusal_payers_read on refusal_payers for select
  using ((select auth.uid()) is not null);
revoke all on table refusal_reasons from anon;
revoke all on table refusal_payers from anon;
revoke insert, update, delete on table refusal_reasons from authenticated;
revoke insert, update, delete on table refusal_payers from authenticated;
grant select on table refusal_reasons to authenticated;
grant select on table refusal_payers to authenticated;

-- 7. The mark a server writer sets is not a permission the caller can borrow.
--
-- update_refusal_flag above uses the transaction mark 0039 introduced. The
-- tester showed the mark can be SET from an authenticated customer session -
-- set_config is open to anyone - so the write succeeded only because
-- authenticated happens to hold no UPDATE grant on users. That is a rule that
-- works by accident, and it stops working the day someone grants one.
--
-- The guard now also requires that the write is being executed by the owner of
-- the users table, which under security definer is the function's owner and
-- cannot be forged: a client cannot become another role. Every existing server
-- writer already satisfies it, because every one of them is security definer
-- (0039, 0075, 0091, 0097, 0173, 0174), and a client setting the mark now gets
-- nowhere.
create or replace function protect_user_account_fields() returns trigger
language plpgsql as $$
declare
  v_owner text;
begin
  select pg_get_userbyid(c.relowner) into v_owner
    from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relname = 'users';
  if auth.uid() is not null and not is_admin()
     and (coalesce(current_setting('marketak.profile_writer', true), '') <> 'on'
          or current_user is distinct from v_owner) then
    if new.is_flagged is distinct from old.is_flagged
       or new.is_blocked is distinct from old.is_blocked
       or new.refusal_count is distinct from old.refusal_count
       or new.profile_complete is distinct from old.profile_complete
       or new.auth_provider is distinct from old.auth_provider then
      raise exception 'account-control fields are server-managed';
    end if;
  end if;
  return new;
end;
$$;
