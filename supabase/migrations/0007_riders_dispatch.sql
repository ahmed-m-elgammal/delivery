-- 0007: riders, shifts, dispatch, alerts (schema-v1 section 6)
create table riders (
  user_id uuid primary key references users (id) on delete cascade,
  vendor_id uuid references vendors (id),
  is_online boolean not null default false,
  current_shift_id uuid,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger riders_updated_at before update on riders
  for each row execute function set_updated_at();

create table rider_locations (
  rider_id uuid primary key references users (id) on delete cascade,
  location geography(Point, 4326) not null,
  accuracy_m numeric,
  updated_at timestamptz not null default now()
);
create trigger rider_locations_updated_at before update on rider_locations
  for each row execute function set_updated_at();

create table shifts (
  id uuid primary key default gen_random_uuid(),
  rider_id uuid not null references users (id) on delete cascade,
  started_at timestamptz not null default now(),
  ended_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger shifts_updated_at before update on shifts
  for each row execute function set_updated_at();

alter table riders
  add constraint riders_current_shift_fk
  foreign key (current_shift_id) references shifts (id);

create table dispatch_offers (
  id uuid primary key default gen_random_uuid(),
  part_id uuid not null references order_parts (id) on delete cascade,
  rider_id uuid not null references users (id),
  offered_at timestamptz not null default now(),
  answer text check (answer in ('accepted', 'declined')),
  answered_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger dispatch_offers_updated_at before update on dispatch_offers
  for each row execute function set_updated_at();

create table alerts (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('vendor_not_accepted')),
  part_id uuid not null references order_parts (id) on delete cascade,
  due_at timestamptz not null,
  fired_at timestamptz,
  resolved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger alerts_updated_at before update on alerts
  for each row execute function set_updated_at();
