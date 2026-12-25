-- 0335: the page is built from the products the search found, not from a walk
-- of the library.
--
-- What was slow. 0334 made the words side right - both bounds of the range are
-- index conditions on library_product_words_word - and the search still took
-- 7.9 s cold on production for ارز, against 96 ms locally. The production plan
-- showed why: the page was assembled by merge joins over library_products and
-- library_product_sections, so every call read all 94,682 products and all
-- 94,682 shelf rows whatever the search matched. On the local database the same
-- statement touched 139,933 shared buffers for a page of 24; the matched set for
-- ارز is 663 products.
--
-- The estimate made it worse and cannot be fixed from here. The function's plan
-- is generic, so the word is a parameter and the planner says 91,882 rows for
-- the range whatever is typed - 663 for ارز, 4,689 for cheese, 91,882 in every
-- plan. A shape that is only fast when the estimate is right is not a fix.
--
-- What this changes. The matched ids are collected once into an array, and the
-- page is read from those ids: `p.id = any(v_ids)`. The products side is then a
-- lookup per matched product rather than a walk of the table, and no part of the
-- statement depends on how many rows the planner thinks the range holds.
--
-- Measured locally, same database, 94,682 products and 890,010 word rows, signed
-- in as a vendor with RLS on:
--
--                        first call for ارز   shared buffers touched
--   0334 (merge joins)        687 ms              139,933
--   this (matched ids)        280 ms                5,605
--
--   warm: ارز 15-31 ms, cheese 278 ms (4,689 matches).
--
-- A lateral join from the matched rows was tried and rejected: it re-planned
-- per row and cheese took 10,140 ms.
--
-- What does not change. The answer: same rows, same order, same page of 24,
-- same keyset cursor, same shelf filter, and the same gate as the first
-- statement - is_library_reader(), 42501, library_browse:not_allowed - with the
-- same definer and the same grants as 0334. The opening page - no word typed -
-- is untouched and keeps 0332's ordered index scan. No table, column, row,
-- trigger or policy changes.

create or replace function public.library_browse(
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
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_key text := coalesce(btrim(public.menu_search_key(p_query)), '');
  -- the words the shopkeeper typed, folded, and the top of each one's range
  v_words text[] := array(select w from unnest(string_to_array(v_key, ' ')) w where w <> '');
  v_tops text[] := array(select w || chr(1114111) from unnest(string_to_array(v_key, ' ')) w where w <> '');
  v_limit int := least(greatest(coalesce(p_limit, 24), 1), 24);
  -- the products every typed word is in, collected once: the page is read from
  -- these, so nothing walks the library to answer a search
  v_ids uuid[];
begin
  -- the whole of the permission, before a row is read
  if not public.is_library_reader() then
    raise exception 'library_browse:not_allowed' using errcode = '42501';
  end if;

  -- 1. no word typed: the page in its own order, which is 0332's index scan
  if v_key = '' then
    return query
    select p.id, p.code, p.name, p.photo_key, s.name, p.price_hint, p.search_key
      from public.library_products p
      join public.library_product_sections m on m.product_id = p.id and m.is_primary
      join public.library_sections s on s.id = m.section_id
     where p.is_active
       and (p_section is null
            or exists (select 1 from public.library_product_sections f
                        where f.product_id = p.id and f.section_id = p_section))
       and (p_after_key is null or p_after_code is null
            or (p.search_key, p.code) > (p_after_key, p_after_code))
     order by p.search_key, p.code
     limit v_limit;
    return;
  end if;

  -- 2. a word typed: the products it names, once, as an array
  select array_agg(f.product_id)
    into v_ids
    from (
      select w.product_id
        from public.library_product_words w
        join unnest(v_words, v_tops) as q (word, top)
          on w.word ~>=~ q.word
         and w.word ~<~ q.top
       group by w.product_id
      having count(distinct q.word)
             = (select count(distinct w2) from unnest(v_words) w2)
    ) f;

  -- 3. the page, read from those products
  return query
  select p.id, p.code, p.name, p.photo_key, s.name, p.price_hint, p.search_key
    from public.library_products p
    join public.library_product_sections m on m.product_id = p.id and m.is_primary
    join public.library_sections s on s.id = m.section_id
   where p.is_active
     and p.id = any(coalesce(v_ids, '{}'::uuid[]))
     and (p_section is null
          or exists (select 1 from public.library_product_sections f
                      where f.product_id = p.id and f.section_id = p_section))
     and (p_after_key is null or p_after_code is null
          or (p.search_key, p.code) > (p_after_key, p_after_code))
   order by p.search_key, p.code
   limit v_limit;
end $$;

revoke all on function public.library_browse(text, uuid, text, text, int) from public, anon;
grant execute on function public.library_browse(text, uuid, text, text, int) to authenticated, service_role;
