-- 0004: catalog, one structure for every vendor type (schema-v1 section 3)
create table categories (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references vendors (id) on delete cascade,
  name jsonb not null,
  note jsonb,
  sort_order int not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger categories_updated_at before update on categories
  for each row execute function set_updated_at();

create table items (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references vendors (id) on delete cascade,
  category_id uuid references categories (id) on delete set null,
  name jsonb not null,
  description jsonb,
  image_key text,
  is_available boolean not null default true,
  needs_preparation boolean not null default true,
  sold_by_weight boolean not null default false,
  price_per_kg bigint,
  attributes jsonb,
  sort_order int not null default 0,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (price_per_kg is null or price_per_kg >= 0)
);
create trigger items_updated_at before update on items
  for each row execute function set_updated_at();

create table item_variants (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references items (id) on delete cascade,
  label jsonb not null,
  price bigint not null check (price >= 0),
  weight_g int,
  pieces int,
  is_available boolean not null default true,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger item_variants_updated_at before update on item_variants
  for each row execute function set_updated_at();

create table weight_options (
  id uuid primary key default gen_random_uuid(),
  item_id uuid not null references items (id) on delete cascade,
  grams int not null check (grams > 0),
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger weight_options_updated_at before update on weight_options
  for each row execute function set_updated_at();

create table option_groups (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references vendors (id) on delete cascade,
  name jsonb not null,
  kind text not null check (kind in ('extra', 'choice')),
  min_select int not null default 0,
  max_select int,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger option_groups_updated_at before update on option_groups
  for each row execute function set_updated_at();

create table item_option_groups (
  item_id uuid not null references items (id) on delete cascade,
  group_id uuid not null references option_groups (id) on delete cascade,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  primary key (item_id, group_id)
);

create table options (
  id uuid primary key default gen_random_uuid(),
  group_id uuid not null references option_groups (id) on delete cascade,
  name jsonb not null,
  price bigint not null default 0 check (price >= 0),
  is_available boolean not null default true,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger options_updated_at before update on options
  for each row execute function set_updated_at();

create table option_variant_prices (
  option_id uuid not null references options (id) on delete cascade,
  variant_id uuid not null references item_variants (id) on delete cascade,
  price bigint not null check (price >= 0),
  created_at timestamptz not null default now(),
  primary key (option_id, variant_id)
);

create table item_edits (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references vendors (id) on delete cascade,
  item_id uuid references items (id) on delete cascade,
  proposed jsonb not null,
  status text not null default 'pending' check (status in ('pending', 'approved', 'rejected')),
  submitted_by uuid references users (id),
  submitted_at timestamptz not null default now(),
  reviewed_by uuid references users (id),
  reviewed_at timestamptz,
  review_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger item_edits_updated_at before update on item_edits
  for each row execute function set_updated_at();
