-- 0003: vendor types, vendors, branches, staff, rider links (schema-v1 section 2)
create table vendor_types (
  code text primary key,
  name jsonb not null,
  icon_key text,
  sort_order int not null default 0,
  is_active boolean not null default true,
  item_attributes_schema jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger vendor_types_updated_at before update on vendor_types
  for each row execute function set_updated_at();

insert into vendor_types (code, name, sort_order) values
  ('restaurant',  '{"ar": "مطعم", "en": "Restaurant"}', 1),
  ('market',      '{"ar": "ماركت", "en": "Market"}', 2),
  ('supermarket', '{"ar": "سوبر ماركت", "en": "Supermarket"}', 3),
  ('store',       '{"ar": "محل", "en": "Store"}', 4);

create table vendors (
  id uuid primary key default gen_random_uuid(),
  type_code text not null references vendor_types (code),
  slug text not null unique,
  name jsonb not null,
  description jsonb,
  logo_key text,
  cover_key text,
  status text not null default 'draft' check (status in ('draft', 'active', 'suspended')),
  delivery_mode text not null default 'platform_riders'
    check (delivery_mode in ('platform_riders', 'own_riders')),
  supports_delivery boolean not null default true,
  supports_pickup boolean not null default false,
  supports_scheduled boolean not null default false,
  is_busy boolean not null default false,
  commission_pct_override numeric,
  attributes jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger vendors_updated_at before update on vendors
  for each row execute function set_updated_at();

create table vendor_branches (
  id uuid primary key default gen_random_uuid(),
  vendor_id uuid not null references vendors (id) on delete cascade,
  name text,
  address text,
  phones text[] not null default '{}',
  location geography(Point, 4326),
  prep_time_min int,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger vendor_branches_updated_at before update on vendor_branches
  for each row execute function set_updated_at();

create table branch_hours (
  branch_id uuid not null references vendor_branches (id) on delete cascade,
  weekday int not null check (weekday between 0 and 6),
  opens time not null,
  closes time not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (branch_id, weekday, opens)
);
create trigger branch_hours_updated_at before update on branch_hours
  for each row execute function set_updated_at();

create table branch_closures (
  id uuid primary key default gen_random_uuid(),
  branch_id uuid not null references vendor_branches (id) on delete cascade,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger branch_closures_updated_at before update on branch_closures
  for each row execute function set_updated_at();

create table vendor_staff (
  vendor_id uuid not null references vendors (id) on delete cascade,
  user_id uuid not null references users (id) on delete cascade,
  staff_role text not null default 'staff' check (staff_role in ('owner', 'staff')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (vendor_id, user_id)
);
create trigger vendor_staff_updated_at before update on vendor_staff
  for each row execute function set_updated_at();

create table vendor_riders (
  vendor_id uuid not null references vendors (id) on delete cascade,
  rider_id uuid not null references users (id) on delete cascade,
  linked_by uuid references users (id),
  linked_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (vendor_id, rider_id)
);
create trigger vendor_riders_updated_at before update on vendor_riders
  for each row execute function set_updated_at();
