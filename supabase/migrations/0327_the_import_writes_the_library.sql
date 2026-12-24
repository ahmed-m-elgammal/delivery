-- 0327: the import is the only writer of the library, and a second run of the
-- same file changes nothing.
--
-- What runs it (plan section 7). One script, by hand, holding the service key,
-- like the seed workflows the repo already has. It reads the product file,
-- uploads the photos, and calls the four functions below with batches of 500
-- rows: start, then apply per batch, then retire, then finish. The script owns
-- the file and the bucket; the database owns the rules, so a run cannot land a
-- product without a shelf, a code that is not LIB-000000, a photo key that is
-- not a stored photo, or a shelf code that does not exist.
--
-- Why the work is a function and not a script. "Running it twice changes
-- nothing" is a property of the database, and a property of the database is one
-- a test can hold shut. So the upsert lives here and the suite calls it twice
-- with the same rows and asserts the counts (supabase/tests/0327_*). The
-- script's own duplicate guard is the code column; this is the same guard,
-- enforced where nothing can route around it.
--
-- What "unchanged" means, exactly. A row whose name, photo, size, hint, shop
-- count, English verdict, size flag, flags and shelf all match is not written
-- at all: no update, no new updated_at, nothing for a later reader to mistake
-- for a change. A run over an unchanged file therefore reports 95,339 unchanged
-- and zero added, zero updated, and the table's updated_at does not move.
--
-- Retirement. A product that has left the source is switched off, never
-- deleted, because vendors hold copies of it (plan section 7). The script sends
-- the codes it saw, and everything else that is still active is retired in one
-- statement. It is the only path that sets is_active to false, and a retired
-- product is refused by the copy (0328).
--
-- Who may call them: the service role, and nobody else. Every function here is
-- security definer with an empty search_path, revoked from public, anon and
-- authenticated, so a vendor's session cannot write the library through them and
-- cannot even see that they exist as callable.

-- 1. open a run --------------------------------------------------------------

create or replace function library_import_start(
  p_source_file text,
  p_source_sha256 text default null
) returns uuid
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_id uuid;
begin
  if coalesce(btrim(p_source_file), '') = '' then
    raise exception 'library_import_start:source_file_required' using errcode = 'P0001';
  end if;
  insert into library_import_runs (source_file, source_sha256)
  values (btrim(p_source_file), nullif(btrim(p_source_sha256), ''))
  returning id into v_id;
  return v_id;
end $$;

-- 2. write one batch ---------------------------------------------------------

create or replace function library_import_apply(
  p_run uuid,
  p_sections jsonb,
  p_products jsonb
) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_sections int := 0;
  v_added int := 0;
  v_updated int := 0;
  v_moved int := 0;
  v_staged int := 0;
  v_changed text[] := '{}';
  v_overlap int := 0;
  v_unknown text;
begin
  if not exists (select 1 from library_import_runs where id = p_run) then
    raise exception 'library_import_apply:unknown_run:%', p_run using errcode = 'P0001';
  end if;
  -- a batch with nothing in it is a broken caller, not a no-op: a run that
  -- reaches the end having written nothing must fail here rather than retire
  -- the whole library afterwards
  if coalesce(jsonb_array_length(p_sections), 0) = 0
     and coalesce(jsonb_array_length(p_products), 0) = 0 then
    raise exception 'library_import_apply:nothing_to_write' using errcode = 'P0001';
  end if;

  -- the shelves, matched on their stable code; a rename lands as an update
  with staged as (
    select * from jsonb_to_recordset(coalesce(p_sections, '[]'::jsonb))
      as t(code text, name jsonb, sort_order int, is_active boolean)
  )
  insert into library_sections (code, name, sort_order, is_active)
  select code, name, coalesce(sort_order, 0), coalesce(is_active, true) from staged
  on conflict (code) do update
    set name = excluded.name,
        sort_order = excluded.sort_order,
        is_active = excluded.is_active
    where library_sections.name is distinct from excluded.name
       or library_sections.sort_order is distinct from excluded.sort_order
       or library_sections.is_active is distinct from excluded.is_active;
  get diagnostics v_sections = row_count;

  -- every shelf a batch names has to exist, or the products in it would be
  -- written and then refused at commit by the shelf rule; say which one, here
  select distinct st.shelf_code into v_unknown
    from jsonb_to_recordset(coalesce(p_products, '[]'::jsonb)) as st(shelf_code text)
   where st.shelf_code is not null
     and not exists (select 1 from library_sections s where s.code = st.shelf_code)
   limit 1;
  if v_unknown is not null then
    raise exception 'library_import_apply:unknown_shelf:%', v_unknown using errcode = 'P0001';
  end if;

  with staged as (
    select * from jsonb_to_recordset(coalesce(p_products, '[]'::jsonb)) as t(
      code text, name jsonb, photo_key text, size_text text, price_hint bigint,
      source_shops int, english_status text, size_stated boolean,
      flags text[], shelf_code text)
  ), written as (
    insert into library_products
      (code, name, photo_key, size_text, price_hint, source_shops,
       english_status, size_stated, flags, is_active)
    select code, name, photo_key, size_text, price_hint, coalesce(source_shops, 0),
           coalesce(english_status, 'ok'), coalesce(size_stated, false),
           coalesce(flags, '{}'), true
      from staged
    on conflict (code) do update
      set name = excluded.name,
          photo_key = excluded.photo_key,
          size_text = excluded.size_text,
          price_hint = excluded.price_hint,
          source_shops = excluded.source_shops,
          english_status = excluded.english_status,
          size_stated = excluded.size_stated,
          flags = excluded.flags,
          is_active = true
      where library_products.name is distinct from excluded.name
         or library_products.photo_key is distinct from excluded.photo_key
         or library_products.size_text is distinct from excluded.size_text
         or library_products.price_hint is distinct from excluded.price_hint
         or library_products.source_shops is distinct from excluded.source_shops
         or library_products.english_status is distinct from excluded.english_status
         or library_products.size_stated is distinct from excluded.size_stated
         or library_products.flags is distinct from excluded.flags
         or library_products.is_active is distinct from true
    returning code, (xmax = 0) as inserted
  )
  select count(*) filter (where inserted),
         count(*) filter (where not inserted),
         coalesce(array_agg(code) filter (where not inserted), '{}')
    into v_added, v_updated, v_changed
    from written;

  select count(*) into v_staged
    from jsonb_to_recordset(coalesce(p_products, '[]'::jsonb)) as t(code text);

  -- the shelf rows. Demote first, then promote, in this transaction: the rule
  -- is deferred to commit, so a product that changes shelf never has two
  -- primaries and never has none.
  -- Demote unconditionally: a product that changed its name AND its shelf in
  -- one batch must still lose its old primary row, or the promote below would
  -- make a second primary and the unique index would refuse the whole batch.
  -- The overlap is subtracted from the count instead, so a product that changed
  -- both is still counted once.
  with staged as (
    select * from jsonb_to_recordset(coalesce(p_products, '[]'::jsonb))
      as t(code text, shelf_code text)
  ), demoted as (
    update library_product_sections m
       set is_primary = false
      from staged st
      join library_products p on p.code = st.code
      join library_sections s on s.code = st.shelf_code
     where m.product_id = p.id and m.is_primary and m.section_id <> s.id
    returning p.code
  )
  select count(*), count(*) filter (where code = any (v_changed))
    into v_moved, v_overlap
    from demoted;

  with staged as (
    select * from jsonb_to_recordset(coalesce(p_products, '[]'::jsonb))
      as t(code text, shelf_code text, shelf_sort int)
  )
  insert into library_product_sections (product_id, section_id, is_primary, sort_order)
  select p.id, s.id, true, coalesce(st.shelf_sort, 0)
    from staged st
    join library_products p on p.code = st.code
    join library_sections s on s.code = st.shelf_code
  on conflict (product_id, section_id) do update
    set is_primary = true,
        sort_order = excluded.sort_order
    where not library_product_sections.is_primary
       or library_product_sections.sort_order is distinct from excluded.sort_order;

  -- a product that only changed shelf changed, so it is an update and not
  -- "unchanged"; one that changed both was counted above, so it is not counted
  -- twice
  v_updated := v_updated + v_moved - v_overlap;

  update library_import_runs
     set sections_written = sections_written + v_sections,
         products_added = products_added + v_added,
         products_updated = products_updated + v_updated,
         products_unchanged = products_unchanged + greatest(v_staged - v_added - v_updated, 0)
   where id = p_run;

  return jsonb_build_object(
    'sections', v_sections, 'added', v_added, 'updated', v_updated,
    'unchanged', greatest(v_staged - v_added - v_updated, 0));
end $$;

-- 3. switch off what the file no longer has ----------------------------------

-- Both lists are required and neither may be empty. An empty product list is
-- not "the file has no products", it is a caller that parsed nothing, and
-- retiring the library on the strength of it is the one mistake this function
-- must not make.
create or replace function library_import_retire(
  p_run uuid,
  p_codes jsonb,
  p_section_codes jsonb,
  p_allow_shrink boolean default false
) returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_products int := 0;
  v_sections int := 0;
  v_active int := 0;
  v_would int := 0;
  -- a file that is a little shorter is a product withdrawn; a file that is much
  -- shorter is a bad download, and the library must not go dark on one
  c_shrink_pct constant numeric := 5;
begin
  if not exists (select 1 from library_import_runs where id = p_run) then
    raise exception 'library_import_retire:unknown_run:%', p_run using errcode = 'P0001';
  end if;
  if jsonb_typeof(coalesce(p_codes, 'null'::jsonb)) <> 'array'
     or jsonb_array_length(p_codes) = 0 then
    raise exception 'library_import_retire:codes_required' using errcode = 'P0001';
  end if;
  if jsonb_typeof(coalesce(p_section_codes, 'null'::jsonb)) <> 'array'
     or jsonb_array_length(p_section_codes) = 0 then
    raise exception 'library_import_retire:section_codes_required' using errcode = 'P0001';
  end if;

  select count(*), count(*) filter (where p.code not in (select value from jsonb_array_elements_text(p_codes)))
    into v_active, v_would
    from library_products p
   where p.is_active;

  if not coalesce(p_allow_shrink, false)
     and v_active > 0
     and v_would::numeric > greatest(v_active * c_shrink_pct / 100, 1) then
    raise exception 'library_import_retire:shrinks_the_library:%_of_%',
      v_would, v_active
      using errcode = 'P0001',
            hint = 'pass allow_shrink when the file really is that much shorter';
  end if;

  update library_products p
     set is_active = false
   where p.is_active
     and p.code not in (select value from jsonb_array_elements_text(p_codes));
  get diagnostics v_products = row_count;

  -- a shelf the file no longer has is switched off the same way: it stays, so
  -- the products already on it keep a shelf, but no screen offers it
  update library_sections s
     set is_active = false
   where s.is_active
     and s.code not in (select value from jsonb_array_elements_text(p_section_codes));
  get diagnostics v_sections = row_count;

  update library_import_runs
     set products_retired = products_retired + v_products,
         sections_retired = sections_retired + v_sections
   where id = p_run;

  return jsonb_build_object('products', v_products, 'sections', v_sections);
end $$;

-- 4. close the run -----------------------------------------------------------

create or replace function library_import_finish(p_run uuid, p_counts jsonb default '{}'::jsonb)
returns jsonb
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_row library_import_runs;
begin
  update library_import_runs
     set finished_at = now(),
         products_skipped = coalesce((p_counts ->> 'skipped')::int, products_skipped),
         photos_uploaded = coalesce((p_counts ->> 'photos_uploaded')::int, photos_uploaded),
         photo_bytes = coalesce((p_counts ->> 'photo_bytes')::bigint, photo_bytes),
         note = coalesce(p_counts ->> 'note', note)
   where id = p_run
  returning * into v_row;
  if v_row.id is null then
    raise exception 'library_import_finish:unknown_run:%', p_run using errcode = 'P0001';
  end if;
  return to_jsonb(v_row);
end $$;

-- 5. the key, and nothing else ----------------------------------------------

revoke all on function library_import_start(text, text) from public, anon, authenticated;
revoke all on function library_import_apply(uuid, jsonb, jsonb) from public, anon, authenticated;
revoke all on function library_import_retire(uuid, jsonb, jsonb, boolean) from public, anon, authenticated;
revoke all on function library_import_finish(uuid, jsonb) from public, anon, authenticated;
grant execute on function library_import_start(text, text) to service_role;
grant execute on function library_import_apply(uuid, jsonb, jsonb) to service_role;
grant execute on function library_import_retire(uuid, jsonb, jsonb, boolean) to service_role;
grant execute on function library_import_finish(uuid, jsonb) to service_role;
