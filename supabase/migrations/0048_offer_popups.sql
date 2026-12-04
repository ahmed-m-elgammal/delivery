-- 0048: the offers popup. Ali (or any approved admin) writes a short
-- announcement in the dashboard and the customer app shows the newest live one
-- on the home screen, so changing it needs no app release.
--
-- One table, no functions. Writes are plain admin-only policies because the
-- table holds no money, status or totals (docs/schema-v1.md section 12 keeps
-- those behind server functions; this is copy). Reads are public: guests
-- browse the app, so the anon role reads too, but only a row that is switched
-- on and inside its dates. An admin also reads the rest, to edit and switch
-- back on.
--
-- Title and text are jsonb {ar, en} like vendor names, and both languages are
-- required so a customer never sees an empty popup in their language.
-- promo_code is display text only: the cart still prices it on the server.
-- There is no image column in v1 (text only); R2 images come later with the
-- upload route, not as a pasted URL.

create table offer_popups (
  id uuid primary key default gen_random_uuid(),
  title jsonb not null,
  body jsonb not null,
  promo_code text,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at > starts_at),
  check (jsonb_typeof(title) = 'object'
         and length(btrim(coalesce(title ->> 'ar', ''))) between 1 and 80
         and length(btrim(coalesce(title ->> 'en', ''))) between 1 and 80),
  check (jsonb_typeof(body) = 'object'
         and length(btrim(coalesce(body ->> 'ar', ''))) between 1 and 300
         and length(btrim(coalesce(body ->> 'en', ''))) between 1 and 300),
  check (promo_code is null or promo_code ~ '^[A-Za-z0-9_-]{3,32}$')
);

create trigger offer_popups_updated_at before update on offer_popups
  for each row execute function set_updated_at();

-- the app asks for the newest live row: switched on, newest start first
create index offer_popups_live_idx on offer_popups (starts_at desc)
  where is_active;

alter table offer_popups enable row level security;

create policy offer_popups_read on offer_popups for select using (
  (is_active and starts_at <= now() and ends_at > now()) or is_admin());
create policy offer_popups_admin_insert on offer_popups for insert
  with check (is_admin());
create policy offer_popups_admin_update on offer_popups for update
  using (is_admin()) with check (is_admin());
create policy offer_popups_admin_delete on offer_popups for delete
  using (is_admin());
