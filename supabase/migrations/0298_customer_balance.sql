-- 0298: the customer's refund balance - rows, never a stored total.
--
-- Ali, 21 Dec 2026, in his words: "the user gets the money into his wallet,
-- that wallet in his profile screen, and in that screen he asks for a refund,
-- and he gets it within 24 to 48 hours."
--
-- What it holds, and what it may never hold. Only refunds fund it: money Ali
-- owes a customer because an order was cancelled or refused after the customer
-- already paid, or because a transfer arrived that no order could take. No
-- top-ups, no transfers in, no transfers between customers, and the only way
-- money leaves as cash is the withdrawal request (0284). Those limits are what
-- keep a merchant refund credit outside Egypt's e-money licensing rules: break
-- one of them and it becomes an e-money business with EGP 30m of paid capital.
-- They are hard constraints, not preferences.
--
-- Why rows and not a number. The balance is the sum of its entries, always.
-- A stored total with nothing behind it is how money quietly goes missing: it
-- cannot be checked against anything, and one bad write is invisible forever.
-- The append-only guard below is the same rule as the rest of the ledger.
--
-- The sign is the direction. A credit is positive, a debit negative, and a row
-- of zero is refused: a row that moves nothing is a row that hides something.

create table if not exists customer_balance_entries (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users (id) on delete cascade,
  -- signed piasters: positive credits the balance, negative spends it
  amount_piasters bigint not null check (amount_piasters <> 0),
  -- why this row exists, as a code the app turns into words (AGENTS.md rule 2:
  -- no user-visible sentence is stored or sent by the server)
  reason text not null check (reason in (
    'refund_order',          -- an order he paid for was cancelled or refused
    'refund_message',        -- a transfer arrived that no order could take
    'order_payment',         -- he paid an order from this balance
    'withdrawal_requested',  -- he asked for the money back (0284)
    'withdrawal_cancelled',  -- the request could not be sent; the money returns
    'admin_credit')),
  -- what caused this row. (source_kind, source_id, reason) is unique, so a
  -- replayed webhook, a second refusal event or a re-run of a sweep can never
  -- pay the same money twice.
  source_kind text check (source_kind in ('claim', 'message', 'order', 'withdrawal')),
  source_id uuid,
  order_id uuid references orders (id),
  note text,
  created_by uuid references users (id),
  created_at timestamptz not null default now(),
  constraint customer_balance_entries_source_shape check (
    (source_kind is null) = (source_id is null))
);

comment on table customer_balance_entries is
  'The customer refund balance as an append-only list of movements. The balance is sum(amount_piasters) for one user and is never stored anywhere.';
comment on column customer_balance_entries.reason is
  'Why the row exists, as a code. The app owns the wording in both languages.';

create unique index if not exists customer_balance_entries_once
  on customer_balance_entries (source_kind, source_id, reason)
  where source_id is not null;

create index if not exists customer_balance_entries_statement
  on customer_balance_entries (user_id, created_at desc);

-- append-only, like every other money table here: a correction is a new row
drop trigger if exists customer_balance_entries_append_only on customer_balance_entries;
create trigger customer_balance_entries_append_only
  before update or delete on customer_balance_entries
  for each row execute function block_append_only();

-- A row may not take the balance below zero, and the check is serialised per
-- customer so two debits at the same instant cannot both see the same money.
-- This is the guard the withdrawal and the checkout both rely on; neither is
-- trusted to have read the balance first.
create or replace function customer_balance_entry_guards() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_balance bigint;
begin
  perform pg_advisory_xact_lock(hashtextextended(new.user_id::text, 0));
  select coalesce(sum(e.amount_piasters), 0) into v_balance
    from customer_balance_entries e where e.user_id = new.user_id;
  if v_balance + new.amount_piasters < 0 then
    raise exception 'the balance cannot go below zero' using errcode = '22023';
  end if;
  return new;
end $$;

drop trigger if exists customer_balance_entries_guard on customer_balance_entries;
create trigger customer_balance_entries_guard
  before insert on customer_balance_entries
  for each row execute function customer_balance_entry_guards();

-- Internal: the balance of one customer. Not granted to any app role, because
-- an argument that names the customer must never be a way to read someone
-- else's money. The customer-facing read is customer_balance_statement below.
create or replace function customer_balance_piasters(p_user uuid) returns bigint
language sql stable security definer set search_path = public, pg_temp as $$
  select coalesce(sum(e.amount_piasters), 0)::bigint
    from customer_balance_entries e
   where e.user_id = p_user
$$;

revoke execute on function customer_balance_piasters(uuid) from public, anon, authenticated;
grant execute on function customer_balance_piasters(uuid) to service_role;

alter table customer_balance_entries enable row level security;

-- a customer reads his own rows; an admin reads every row. Nobody writes it
-- from a client: the credit comes from the refund paths (0296) and the debit
-- from the checkout (0286) and the withdrawal (0297), all of them functions.
drop policy if exists customer_balance_entries_read on customer_balance_entries;
create policy customer_balance_entries_read on customer_balance_entries
  for select using (user_id = (select auth.uid()) or is_admin());

grant select on customer_balance_entries to authenticated, service_role;

-- The profile screen's read: the balance, and what it is made of, newest first.
-- Answers codes and numbers, never a sentence.
create or replace function customer_balance_statement(p_limit int default 50)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_limit int := least(greatest(coalesce(p_limit, 50), 1), 200);
begin
  if v_uid is null then
    raise exception 'sign in to read your balance' using errcode = '42501';
  end if;

  return jsonb_build_object(
    'balancePiasters', customer_balance_piasters(v_uid),
    'rows', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', e.id,
               'at', e.created_at,
               'reason', e.reason,
               'amountPiasters', e.amount_piasters,
               'orderId', e.order_id,
               'orderCode', case when e.order_id is null then null else order_code(e.order_id) end,
               'withdrawalId', case when e.source_kind = 'withdrawal' then e.source_id end,
               'note', e.note) order by e.created_at desc, e.id desc)
        from (
          select * from customer_balance_entries
           where user_id = v_uid
           order by created_at desc, id desc
           limit v_limit) e), '[]'::jsonb));
end $$;

revoke execute on function customer_balance_statement(int) from public, anon;
grant execute on function customer_balance_statement(int) to authenticated;
