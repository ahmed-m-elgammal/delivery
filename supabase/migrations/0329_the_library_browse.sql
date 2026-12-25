-- 0329: what the library screen reads: a page of products, in either language,
-- on one shelf or on all of them.
--
-- The plan's rule (plan-item-library-v1, section 1): a vendor opens the library
-- from his own menu, types a name in Arabic or English, or picks one of the 41
-- shelves, and reads products with their pictures. The screen never reads the
-- two tables itself. It asks this function, because the search is a folded
-- prefix and the fold lives in the database (menu_search_key, 0052): a screen
-- that folded in the browser would have to repeat that function's Arabic rules
-- (harakat dropped, tatweel dropped, alef and hamza to bare alef, ta marbuta to
-- ha, alef maqsura to ya) and the day the two drifted apart, a shopkeeper would
-- type a word that exists and be shown nothing.
--
-- What it reads and what it never does. It reads library_products and the
-- product's primary shelf row, which 0325 keeps true by constraint. It writes
-- nothing, prices nothing and copies nothing: the add is its own door (0328
-- reads the row the copy will use), and this function is the browse alone.
-- Security invoker on purpose, so 0325's policy answers for itself: a vendor's
-- own session reads the library, and nobody else's does. The guard below is the
-- refusal shape the rest of the app uses for "not yours" (42501), not a second
-- permission system.
--
-- The search. A folded prefix on either key: search_key is the Arabic name
-- followed by the English one (0325), and search_key_en is the English alone.
-- Both carry a text_pattern_ops index, which is what makes "starts with these
-- letters" a range in an index instead of a scan of 94,772 rows. A word in the
-- middle of a name does not match, and that is the plan's choice, not an
-- oversight: the index is the whole reason the screen answers while the vendor
-- types. The pattern is escaped here so a % or an _ typed into the box is a
-- letter and not a wildcard.
--
-- A page stays at 24. The limit is clamped in the function and not trusted from
-- the screen, so no build can ask for the library in one answer: 24 is what a
-- phone draws without a stall, and the next page is a keyset after the last row
-- the screen holds ((search_key, code), both returned as sort_key and code).
-- The order is the folded name and then the code, so a page boundary can never
-- repeat or skip a row, and products that share a name sit together.
--
-- A retired product is not browsable. The import switches a product off instead
-- of deleting it (0327) because vendors hold copies; a product we have
-- withdrawn has no business in a list a vendor is picking from, and 0328
-- refuses the add as well, so the two doors agree.

create or replace function library_browse(
  p_query text default null,
  p_section uuid default null,
  p_after_key text default null,
  p_after_code text default null,
  p_limit int default 24
) returns table (
  id uuid,
  code text,
  name jsonb,
  photo_key text,
  section_name jsonb,
  -- the median of the shops that listed it, in piasters: a hint the price
  -- field shows and never a price anyone is charged (plan assumption 8)
  price_hint bigint,
  sort_key text
)
language plpgsql stable security invoker set search_path = public, pg_temp as $$
declare
  v_key text := btrim(menu_search_key(p_query));
  -- a % or an _ in the box is a letter, not a wildcard
  v_like text := replace(replace(replace(v_key, '\', '\\'), '%', '\%'), '_', '\_') || '%';
  v_limit int := least(greatest(coalesce(p_limit, 24), 1), 24);
begin
  if not is_library_reader() then
    raise exception 'library_browse:not_allowed' using errcode = '42501';
  end if;

  return query
  select p.id, p.code, p.name, p.photo_key, s.name, p.price_hint, p.search_key
    from library_products p
    join library_product_sections m on m.product_id = p.id and m.is_primary
    join library_sections s on s.id = m.section_id
   where p.is_active
     -- a shelf narrows the list; a product can sit on more than one, so this is
     -- a membership test and not the primary row alone
     and (p_section is null
          or exists (select 1 from library_product_sections f
                      where f.product_id = p.id and f.section_id = p_section))
     and (v_key = ''
          or p.search_key like v_like
          or p.search_key_en like v_like)
     and (p_after_key is null or p_after_code is null
          or (p.search_key, p.code) > (p_after_key, p_after_code))
   order by p.search_key, p.code
   limit v_limit;
end $$;

revoke all on function library_browse(text, uuid, text, text, int) from public, anon;
grant execute on function library_browse(text, uuid, text, text, int) to authenticated, service_role;
