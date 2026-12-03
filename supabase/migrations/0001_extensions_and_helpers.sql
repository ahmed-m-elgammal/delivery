-- 0001: extensions and shared helper functions
create extension if not exists pgcrypto;
create extension if not exists postgis;

-- updated_at maintenance
create or replace function set_updated_at() returns trigger
language plpgsql as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- guard for append-only tables (second guard after missing update/delete policies)
create or replace function block_append_only() returns trigger
language plpgsql as $$
begin
  raise exception 'append-only table: %', TG_TABLE_NAME;
end;
$$;
