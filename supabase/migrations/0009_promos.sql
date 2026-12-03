-- 0009: promos and uses (schema-v1 section 8, rules-v1 Q7-Q10, Q54, Q55)
create table promos (
  id uuid primary key default gen_random_uuid(),
  code text not null,
  source text not null check (source in ('platform', 'vendor')),
  vendor_id uuid references vendors (id),
  applies_to text not null check (applies_to in ('products', 'delivery_fee', 'both')),
  discount_type text not null check (discount_type in ('percent', 'fixed', 'free_delivery')),
  value numeric,
  max_discount bigint,
  total_limit int,
  starts_at timestamptz not null,
  expires_at timestamptz not null,
  reuse_mode text not null default 'single_use'
    check (reuse_mode in ('single_use', 'reusable_until_expiry')),
  status text not null default 'draft'
    check (status in ('draft', 'pending', 'active', 'rejected', 'expired')),
  approved_by uuid references users (id),
  funded_by text not null check (funded_by in ('vendor', 'platform')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (source <> 'vendor' or vendor_id is not null),
  check (funded_by = source)
);
create unique index promos_code_unique on promos (upper(code));
create trigger promos_updated_at before update on promos
  for each row execute function set_updated_at();

alter table orders
  add constraint orders_promo_fk foreign key (promo_id) references promos (id);

create table promo_uses (
  id uuid primary key default gen_random_uuid(),
  promo_id uuid not null references promos (id) on delete cascade,
  user_id uuid not null references users (id),
  order_id uuid not null references orders (id),
  amount bigint not null,
  at timestamptz not null default now(),
  unique (promo_id, order_id)
);
