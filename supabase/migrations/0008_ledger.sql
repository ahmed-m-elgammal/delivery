-- 0008: append-only cash ledger and settlements (schema-v1 section 7)
-- account_type includes 'platform' so the commission (platform_fee) entry has
-- an account; schema-v1 listed only rider/vendor/customer [MY PICK, flagged].
create table ledger_entries (
  id bigserial primary key,
  account_type text not null check (account_type in ('rider', 'vendor', 'customer', 'platform')),
  account_id uuid not null,
  order_id uuid references orders (id),
  part_id uuid references order_parts (id),
  entry_type text not null check (entry_type in (
    'cash_collected', 'rider_earning', 'vendor_food_due', 'platform_fee',
    'refusal_fee', 'refusal_food_due', 'settlement', 'adjustment')),
  amount bigint not null,
  settlement_id uuid,
  reverses_entry_id bigint references ledger_entries (id),
  note text,
  created_by uuid references users (id),
  created_at timestamptz not null default now()
);
create trigger ledger_entries_append_only
  before update or delete on ledger_entries
  for each row execute function block_append_only();

create table settlements (
  id uuid primary key default gen_random_uuid(),
  account_type text not null check (account_type in ('rider', 'vendor', 'customer')),
  account_id uuid not null,
  amount bigint not null,
  settled_by uuid references users (id),
  settled_at timestamptz not null default now(),
  note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger settlements_updated_at before update on settlements
  for each row execute function set_updated_at();

alter table ledger_entries
  add constraint ledger_entries_settlement_fk
  foreign key (settlement_id) references settlements (id);
