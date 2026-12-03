-- 0006: orders, parts, items, price events, refusals (schema-v1 section 5)
create table orders (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references users (id),
  quote_id uuid,
  address_id uuid references addresses (id),
  address_line text,
  address_phone text,
  address_location geography(Point, 4326),
  payment_method text not null default 'cash' check (payment_method in ('cash')),
  scheduled_for timestamptz,
  items_total bigint not null default 0,
  delivery_fee_total bigint not null default 0,
  discount_total bigint not null default 0,
  total_payable bigint not null default 0,
  promo_id uuid,
  fee_formula text check (fee_formula in ('additive', 'compounding')),
  extra_vendor_pct numeric,
  out_of_range boolean not null default false,
  settings_snapshot jsonb,
  derived_status text,
  placed_at timestamptz not null default now(),
  cancelled_at timestamptz,
  cancel_reason text,
  needs_confirmation_call boolean not null default false,
  call_confirmed_by uuid references users (id),
  call_confirmed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger orders_updated_at before update on orders
  for each row execute function set_updated_at();

alter table order_events
  add constraint order_events_order_fk foreign key (order_id) references orders (id);

create table order_parts (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references orders (id) on delete cascade,
  vendor_id uuid not null references vendors (id),
  branch_id uuid references vendor_branches (id),
  fulfilment text not null default 'delivery' check (fulfilment in ('delivery', 'pickup')),
  delivery_mode text not null default 'platform_riders'
    check (delivery_mode in ('platform_riders', 'own_riders')),
  flow_code text not null references status_flows (code),
  status_code text not null default 'placed',
  items_total bigint not null default 0,
  delivery_fee_step bigint not null default 0,
  discount bigint not null default 0,
  commission_pct numeric,
  commission_amount bigint,
  vendor_payable bigint,
  prep_time_min int,
  release_at timestamptz,
  accepted_at timestamptz,
  ready_at timestamptz,
  rider_id uuid references users (id),
  cancellable_until timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (fulfilment = 'delivery' or (rider_id is null and delivery_fee_step = 0))
);
create trigger order_parts_updated_at before update on order_parts
  for each row execute function set_updated_at();

alter table order_events
  add constraint order_events_part_fk foreign key (part_id) references order_parts (id);

create table order_items (
  id uuid primary key default gen_random_uuid(),
  part_id uuid not null references order_parts (id) on delete cascade,
  item_id uuid references items (id),
  item_name jsonb not null,
  variant_label jsonb,
  options jsonb,
  note text,
  quantity int not null check (quantity > 0),
  unit_price bigint not null,
  line_total bigint not null,
  is_unavailable boolean not null default false,
  unavailable_at timestamptz,
  cancelled_at timestamptz,
  ordered_grams int,
  final_grams int,
  estimated_total bigint,
  final_total bigint,
  final_set_by uuid references users (id),
  final_set_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger order_items_updated_at before update on order_items
  for each row execute function set_updated_at();

create table order_item_price_events (
  id bigserial primary key,
  order_item_id uuid not null references order_items (id) on delete cascade,
  final_grams int,
  final_total bigint not null,
  actor_id uuid,
  at timestamptz not null default now()
);
create trigger order_item_price_events_append_only
  before update or delete on order_item_price_events
  for each row execute function block_append_only();

create table refusals (
  id uuid primary key default gen_random_uuid(),
  part_id uuid not null references order_parts (id),
  customer_id uuid not null references users (id),
  reason text,
  at timestamptz not null default now(),
  created_at timestamptz not null default now()
);
