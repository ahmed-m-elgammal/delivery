-- 0005: status configuration and append-only order events (schema-v1 section 4)
create table status_flows (
  code text primary key,
  name jsonb not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table status_steps (
  flow_code text not null references status_flows (code) on delete cascade,
  code text not null,
  position int not null,
  set_by_roles text[] not null default '{}',
  text_key text not null,
  notifies boolean not null default true,
  is_terminal boolean not null default false,
  kind text not null default 'normal' check (kind in ('normal', 'cancel', 'reject')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (flow_code, code)
);

insert into status_flows (code, name) values
  ('delivery_platform',  '{"ar": "توصيل عبر راد", "en": "Platform delivery"}'),
  ('delivery_own_rider', '{"ar": "توصيل بمندوب المحل", "en": "Vendor rider delivery"}'),
  ('pickup',             '{"ar": "استلام من المحل", "en": "Pickup"}');

-- default delivery steps [MY PICK names]
insert into status_steps (flow_code, code, position, set_by_roles, text_key, notifies, is_terminal, kind) values
  ('delivery_platform', 'placed',     10, array['system'],       'status.placed',      true,  false, 'normal'),
  ('delivery_platform', 'accepted',   20, array['vendor_staff'], 'status.accepted',    true,  false, 'normal'),
  ('delivery_platform', 'preparing',  30, array['vendor_staff'], 'status.preparing',   true,  false, 'normal'),
  ('delivery_platform', 'ready',      40, array['vendor_staff'], 'status.ready',       true,  false, 'normal'),
  ('delivery_platform', 'picked_up',  50, array['rider'],        'status.picked_up',   true,  false, 'normal'),
  ('delivery_platform', 'on_the_way', 60, array['rider'],        'status.on_the_way',  true,  false, 'normal'),
  ('delivery_platform', 'delivered',  70, array['rider'],        'status.delivered',   true,  true,  'normal'),
  ('delivery_platform', 'cancelled',  90, array['system', 'admin'], 'status.cancelled', true, true, 'cancel'),
  ('delivery_platform', 'rejected',   91, array['vendor_staff'], 'status.rejected',    true,  true,  'reject'),
  ('delivery_own_rider', 'placed',    10, array['system'],       'status.placed',      true,  false, 'normal'),
  ('delivery_own_rider', 'accepted',  20, array['vendor_staff'], 'status.accepted',    true,  false, 'normal'),
  ('delivery_own_rider', 'preparing', 30, array['vendor_staff'], 'status.preparing',   true,  false, 'normal'),
  ('delivery_own_rider', 'ready',     40, array['vendor_staff'], 'status.ready',       true,  false, 'normal'),
  ('delivery_own_rider', 'picked_up', 50, array['rider', 'vendor_staff'], 'status.picked_up', true, false, 'normal'),
  ('delivery_own_rider', 'on_the_way', 60, array['rider', 'vendor_staff'], 'status.on_the_way', true, false, 'normal'),
  ('delivery_own_rider', 'delivered', 70, array['rider', 'vendor_staff'], 'status.delivered', true, true, 'normal'),
  ('delivery_own_rider', 'cancelled', 90, array['system', 'admin'], 'status.cancelled', true, true, 'cancel'),
  ('delivery_own_rider', 'rejected',  91, array['vendor_staff'], 'status.rejected',    true,  true, 'reject'),
  ('pickup', 'placed',           10, array['system'],       'status.placed',           true,  false, 'normal'),
  ('pickup', 'accepted',         20, array['vendor_staff'], 'status.accepted',         true,  false, 'normal'),
  ('pickup', 'preparing',        30, array['vendor_staff'], 'status.preparing',        true,  false, 'normal'),
  ('pickup', 'ready_for_pickup', 40, array['vendor_staff'], 'status.ready_for_pickup', true,  false, 'normal'),
  ('pickup', 'collected',        50, array['vendor_staff'], 'status.collected',        true,  true,  'normal'),
  ('pickup', 'cancelled',        90, array['system', 'admin'], 'status.cancelled',     true,  true,  'cancel'),
  ('pickup', 'rejected',         91, array['vendor_staff'], 'status.rejected',         true,  true,  'reject');

create table order_events (
  id bigserial primary key,
  order_id uuid not null,
  part_id uuid,
  status_code text not null,
  actor_id uuid,
  actor_role text,
  at timestamptz not null default now(),
  note text,
  meta jsonb
);
-- foreign keys to orders/order_parts are added in 0006 once those tables exist
create trigger order_events_append_only
  before update or delete on order_events
  for each row execute function block_append_only();
