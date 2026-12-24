-- 0325: the item library: 41 shelves and the products of the source file that
-- belong to no shop, and the rule that no product enters it without a shelf.
-- The file holds 95,339 rows; the import drops 8 stub names and merges 82 rows
-- that share a folded name and a photo, so the library holds 95,249.
--
-- What it is for (approved plan: plan-item-library-v1, sections 1 and 2). A
-- vendor opens the library from his menu, searches it in Arabic or English, and
-- adds a product to his own menu at his own price. The library is ours: it has
-- no vendor, no stock, no order and no price anyone is charged, which is what
-- keeps it clear of every table a shop already uses. Nothing in this migration
-- reads or writes items, orders, the ledger, riders, settlements or vendors.
--
-- Why the shelf is its own table and not a column on the product. A product can
-- sit on more than one shelf (the plan's example: a jar of Nutella belongs on
-- spreads and on breakfast), and exactly one of those rows is primary. Ali's
-- rule - no product enters the library without a shelf - is enforced here and
-- not on a screen: the primary row is what makes the rule true, so two deferred
-- constraint triggers refuse, at commit, a product that has none and a shelf
-- change that would leave one without. Deferred is what lets a product and its
-- primary row be written in either order inside one transaction.
--
-- The search key. search_key is a stored generated column built from both names
-- with the function the repo already folds Arabic with (menu_search_key, 0052),
-- so جبنة and جبنه are one key, أ and ا are one letter, and a search in either
-- language finds the product. The text_pattern_ops index on it is what turns
-- "starts with these letters" into a lookup instead of a scan; it is the index
-- the whole search depends on, and its size is measured in the pull request.
--
-- Who reads and who writes. A signed-in vendor reads, and so does an admin.
-- Nobody else reads, and no client writes at all: the only writer is the import
-- (0327), which runs on the service role. There is no admin edit screen in v1 -
-- a rename is a row in the import file (plan section 6) - so no policy here
-- grants an update, and the service role policy exists for the import alone.
--
-- Two columns here are not in the plan's table, and both are facts the source
-- file carries: english_status (ok / blank / filled, the cleaning pass's own
-- verdict on the English name) and size_stated (whether the source said the
-- name holds a size). The plan's size_text stays, because a later file may
-- carry the size on its own, but this file does not: the size sits inside the
-- name (plan assumption 9), so size_text is null for every row today.

-- 1. the shelves -------------------------------------------------------------

create table if not exists library_sections (
  id uuid primary key default gen_random_uuid(),
  -- stable and English: a rename of the Arabic never touches it, so the import
  -- matches a shelf on this and nothing else (plan assumption 10)
  code text not null unique,
  name jsonb not null,
  sort_order int not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint library_sections_code_shape
    check (code ~ '^[a-z][a-z0-9]*(_[a-z0-9]+)*$'),
  -- both languages, always: rule 2 forbids a user-visible string in one
  constraint library_sections_name_both
    check (jsonb_typeof(name) = 'object'
           and length(btrim(coalesce(name ->> 'ar', ''))) > 0
           and length(btrim(coalesce(name ->> 'en', ''))) > 0)
);
create trigger library_sections_updated_at before update on library_sections
  for each row execute function set_updated_at();

-- 2. the products ------------------------------------------------------------

create or replace function library_search_key(p_name jsonb) returns text
language sql immutable parallel safe set search_path = public, pg_temp as $$
  -- both names, so a search in either language hits; the fold is the repo's own
  select menu_search_key(coalesce(p_name ->> 'ar', '') || ' ' || coalesce(p_name ->> 'en', ''))
$$;

create table if not exists library_products (
  id uuid primary key default gen_random_uuid(),
  -- LIB-000001, the file's own id. This is the fixed code Ali asked for: a
  -- later run matches on it, so a product is updated and never duplicated.
  code text not null unique,
  -- {ar, en?}: the Arabic exactly as the source wrote it, and no English where
  -- the source had none (2,942 products). Nothing is invented to fill a gap.
  name jsonb not null,
  photo_key text,
  size_text text,
  -- piasters, the median of the shops that listed it. A hint, never a price
  -- anyone is charged (plan assumption 8).
  price_hint bigint,
  source_shops int not null default 0,
  english_status text not null default 'ok',
  size_stated boolean not null default false,
  flags text[] not null default '{}',
  -- a product that leaves the source is switched off, never deleted, because
  -- vendors already hold copies of it (plan section 7)
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid references users (id),
  -- the Arabic side of the search, and the English side on its own: an English
  -- prefix never starts a key that begins with the Arabic name, so English gets
  -- its own key and its own index rather than a scan
  search_key text generated always as (library_search_key(name)) stored,
  search_key_en text generated always as (menu_search_key(coalesce(name ->> 'en', ''))) stored,
  constraint library_products_code_shape check (code ~ '^LIB-[0-9]{6}$'),
  constraint library_products_name_ar
    check (jsonb_typeof(name) = 'object'
           and length(btrim(coalesce(name ->> 'ar', ''))) > 0),
  -- English may be absent (plan assumption 7); when it is present it is text
  constraint library_products_name_en
    check (name ->> 'en' is null or length(btrim(name ->> 'en')) > 0),
  constraint library_products_price_hint check (price_hint is null or price_hint >= 0),
  constraint library_products_source_shops check (source_shops >= 0),
  constraint library_products_english_status
    check (english_status in ('ok', 'blank', 'filled'))
);
create trigger library_products_updated_at before update on library_products
  for each row execute function set_updated_at();

-- The index the search is built on: a prefix of the folded name is a range in
-- this index, which is a lookup and not a scan. text_pattern_ops is what makes
-- that true under any collation, which is why it is named here rather than left
-- to the database's default operator class.
create index if not exists library_products_search_key
  on library_products (search_key text_pattern_ops);
create index if not exists library_products_search_key_en
  on library_products (search_key_en text_pattern_ops);

-- 3. which shelf, and which one is the shelf --------------------------------

create table if not exists library_product_sections (
  product_id uuid not null references library_products (id) on delete cascade,
  section_id uuid not null references library_sections (id),
  is_primary boolean not null default false,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  primary key (product_id, section_id)
);
-- one primary row per product, refused by the index rather than by a trigger
create unique index if not exists library_product_sections_one_primary
  on library_product_sections (product_id) where is_primary;
-- the shelf chips read a shelf, in order, which is this index
create index if not exists library_product_sections_section
  on library_product_sections (section_id, sort_order);

-- Ali's rule, at commit: a product row with no primary shelf row is refused.
create or replace function library_product_needs_a_shelf() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if not exists (select 1 from library_product_sections
                  where product_id = new.id and is_primary) then
    raise exception 'library:product_without_a_shelf:%', new.code
      using errcode = 'P0001',
            hint = 'write its library_product_sections row with is_primary = true in the same transaction';
  end if;
  return null;
end $$;

create constraint trigger library_products_need_a_shelf
  after insert on library_products
  deferrable initially deferred
  for each row execute function library_product_needs_a_shelf();

-- The same rule from the other side: a shelf row deleted or demoted must not
-- leave its product without one. Deferred, so a swap (demote the old, promote
-- the new) is one transaction and passes.
create or replace function library_shelf_stays_primary() returns trigger
language plpgsql set search_path = public, pg_temp as $$
begin
  if exists (select 1 from library_products where id = old.product_id)
     and not exists (select 1 from library_product_sections
                      where product_id = old.product_id and is_primary) then
    raise exception 'library:product_without_a_shelf:%', old.product_id
      using errcode = 'P0001',
            hint = 'promote another shelf row in the same transaction';
  end if;
  return null;
end $$;

create constraint trigger library_product_sections_keep_a_shelf
  after delete or update on library_product_sections
  deferrable initially deferred
  for each row execute function library_shelf_stays_primary();

-- 4. one row per import ------------------------------------------------------

create table if not exists library_import_runs (
  id uuid primary key default gen_random_uuid(),
  source_file text not null,
  source_sha256 text,
  sections_written int not null default 0,
  products_added int not null default 0,
  products_updated int not null default 0,
  products_unchanged int not null default 0,
  products_retired int not null default 0,
  sections_retired int not null default 0,
  products_skipped int not null default 0,
  photos_uploaded int not null default 0,
  photo_bytes bigint not null default 0,
  started_at timestamptz not null default now(),
  finished_at timestamptz,
  note text
);

-- 5. who may read it, and who may write it ----------------------------------

-- A signed-in vendor, or an admin. Security definer so the check itself does
-- not depend on the reader's own policies on vendor_staff or user_roles.
create or replace function is_library_reader() returns boolean
language sql stable security definer set search_path = public, pg_temp as $$
  select auth.uid() is not null
     and (is_admin()
          or exists (select 1 from vendor_staff where user_id = auth.uid()))
$$;

alter table library_sections enable row level security;
alter table library_products enable row level security;
alter table library_product_sections enable row level security;
alter table library_import_runs enable row level security;

create policy library_sections_read on library_sections
  for select to authenticated using (is_library_reader());
create policy library_products_read on library_products
  for select to authenticated using (is_library_reader());
create policy library_product_sections_read on library_product_sections
  for select to authenticated using (is_library_reader());
-- the run log is the admin's answer to "what changed last month"; a vendor has
-- no reason to read it, and no policy means no rows for one
create policy library_import_runs_read on library_import_runs
  for select to authenticated using (is_admin());

-- The import writes, and it holds the service key. It is the only writer: no
-- policy above grants an insert, an update or a delete to a client.
create policy library_sections_import on library_sections
  for all to service_role using (true) with check (true);
create policy library_products_import on library_products
  for all to service_role using (true) with check (true);
create policy library_product_sections_import on library_product_sections
  for all to service_role using (true) with check (true);
create policy library_import_runs_import on library_import_runs
  for all to service_role using (true) with check (true);

-- The select grants are what the API-role guard (007z) asks of every public
-- table; the policies above decide which rows answer. anon holds the grant and
-- no policy, so it reads nothing.
revoke all on table library_sections from public, anon, authenticated;
revoke all on table library_products from public, anon, authenticated;
revoke all on table library_product_sections from public, anon, authenticated;
revoke all on table library_import_runs from public, anon, authenticated;
grant select on table library_sections to anon, authenticated, service_role;
grant select on table library_products to anon, authenticated, service_role;
grant select on table library_product_sections to anon, authenticated, service_role;
grant select on table library_import_runs to anon, authenticated, service_role;
grant insert, update, delete on table library_sections to service_role;
grant insert, update, delete on table library_products to service_role;
grant insert, update, delete on table library_product_sections to service_role;
grant insert, update, delete on table library_import_runs to service_role;

revoke all on function is_library_reader() from public, anon;
grant execute on function is_library_reader() to authenticated, service_role;
revoke all on function library_search_key(jsonb) from public, anon, authenticated;
grant execute on function library_search_key(jsonb) to service_role;
revoke all on function library_product_needs_a_shelf() from public, anon, authenticated;
revoke all on function library_shelf_stays_primary() from public, anon, authenticated;
