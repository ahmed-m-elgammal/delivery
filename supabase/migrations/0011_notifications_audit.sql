-- 0011: notifications and audit log (schema-v1 section 10)
create table notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references users (id) on delete cascade,
  order_id uuid references orders (id),
  part_id uuid references order_parts (id),
  type text not null,
  status_code text,
  text_key text,
  params jsonb,
  delivery_state text not null default 'pending'
    check (delivery_state in ('pending', 'sent', 'failed')),
  created_at timestamptz not null default now(),
  sent_at timestamptz,
  read_at timestamptz
);

create table audit_log (
  id bigserial primary key,
  actor_id uuid,
  action text not null,
  table_name text,
  row_id text,
  diff jsonb,
  at timestamptz not null default now()
);
create trigger audit_log_append_only
  before update or delete on audit_log
  for each row execute function block_append_only();
