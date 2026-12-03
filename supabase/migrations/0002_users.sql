-- 0002: people and roles (schema-v1 section 1)
create table users (
  id uuid primary key references auth.users (id) on delete cascade,
  auth_provider text not null check (auth_provider in ('google', 'apple')),
  display_name text,
  email text,
  phone text,
  locale text not null default 'ar' check (locale in ('ar', 'en')),
  profile_complete boolean not null default false,
  refusal_count int not null default 0,
  is_flagged boolean not null default false,
  is_blocked boolean not null default false,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger users_updated_at before update on users
  for each row execute function set_updated_at();

create table user_roles (
  user_id uuid not null references users (id) on delete cascade,
  role text not null check (role in ('customer', 'rider', 'vendor_staff', 'admin')),
  status text not null default 'requested' check (status in ('requested', 'approved', 'rejected', 'revoked')),
  requested_at timestamptz not null default now(),
  decided_by uuid references users (id),
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, role)
);
create trigger user_roles_updated_at before update on user_roles
  for each row execute function set_updated_at();

create table addresses (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users (id) on delete cascade,
  label text,
  line text,
  phone text,
  location geography(Point, 4326) not null,
  is_default boolean not null default false,
  deleted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger addresses_updated_at before update on addresses
  for each row execute function set_updated_at();

create table device_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users (id) on delete cascade,
  fcm_token text not null unique,
  platform text not null check (platform in ('android', 'ios', 'web')),
  last_seen_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger device_tokens_updated_at before update on device_tokens
  for each row execute function set_updated_at();

create table user_blocks (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users (id) on delete cascade,
  reason text,
  blocked_by uuid references users (id),
  blocked_at timestamptz not null default now(),
  lifted_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger user_blocks_updated_at before update on user_blocks
  for each row execute function set_updated_at();
