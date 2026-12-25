-- 0334: the reader is checked once per call, and a typed word is a range in the
-- words index on both ends.
--
-- What was slow. 0333 made the search read the words index, and on production
-- it still ran past the statement timeout. Measured locally as a signed-in
-- vendor with row level security on, 94,682 products and 890,010 word rows:
-- ارز took 36.7 s and شيدر 22.4 s. The plan showed why, in two parts.
--
--   1. The upper bound was an expression over a joined row - `w.word ~<~
--      (q.word || chr(1114111))` - so it could not be an index condition and
--      became a filter. For ارز the index read 440,272 entries and the filter
--      threw away 433,171 of them.
--   2. Every row either side of that read paid the reader check:
--      is_library_reader(), a subquery into vendor_staff, evaluated per row by
--      the read policy. Scanning the 890,010 word rows with the policy on took
--      58.0 s, about 65 us a row, so the 440,272-entry scan spent 28.6 s on the
--      check alone. The other side hashed all 94,682 products and their 94,682
--      shelf rows, again with the check per row. About 189,500 checks for one
--      search, against about 48 for the opening page - the same check, 4,000
--      times the rows.
--
-- What this changes, and it is two things because neither is enough alone.
--
--   1. Both ends of the range are plain values. The typed words and their upper
--      bounds are unnested together, so the index condition is
--      `word ~>=~ q.word and word ~<~ q.hi` and the scan reads the words that
--      start with what was typed - 7,101 entries for ارز instead of 440,272.
--      Measured alone, still with the policy per row: 2,509 ms, 1,992 ms and
--      1,472 ms for ارز, شيدر and cheese. Better, and not good enough.
--
--   2. The reader is checked once. The function keeps the same gate at the top
--      - is_library_reader(), raising library_browse:not_allowed with 42501,
--      the same code and message the screen already handles - and then reads
--      the library through its owner's rights, so the policy is not paid per
--      row. Nothing else about who may read changes: the gate is the whole of
--      the permission, it runs before any read, and a caller who is not a
--      vendor's staff or an admin gets the exception and never a row. Measured
--      with both: 96 ms, 79 ms and 149 ms, the opening page unchanged at 8 ms
--      locally, and the same 42501 for a signed-in user who is not staff.
--
-- What does not change. The answer: same rows, same order, same page of 24,
-- same keyset cursor, same shelf filter. The library stays global - it has no
-- vendor or branch column, and the reader rule is the same one for every
-- vendor, which is what it already was. No table, column, row, trigger or
-- policy changes; the policies stay exactly as 0325 and 0330 wrote them, and
-- they still govern every other reader of these tables.
--
-- What is deliberate about the rights. `set search_path = ''` and every object
-- schema-qualified, so nothing resolves through a caller's path. No dynamic
-- SQL. The argument list does not change, so there is one callable signature
-- and no older version left behind. Execute is revoked from PUBLIC and anon and
-- granted to authenticated (the vendor's own session, the only caller) and
-- service_role (the import and the checks, which read the library through it
-- too).
--
-- The reviewer's fifteen query shapes were compared row for row against the
-- pre-0333 function; this body returns the same rows in the same order for all
-- of them, and the suite's own library tests pass.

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
  -- the words the shopkeeper typed, folded, and the top of each one's range: a
  -- prefix of a word is everything from the word up to the word with the last
  -- code point after it
  v_words text[] := array(select w from unnest(string_to_array(v_key, ' ')) w where w <> '');
  v_tops text[] := array(select w || chr(1114111) from unnest(string_to_array(v_key, ' ')) w where w <> '');
  v_limit int := least(greatest(coalesce(p_limit, 24), 1), 24);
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

  -- 2. a word typed: the products it names, then the page of them
  return query
  with found as materialized (
    select w.product_id
      from unnest(v_words, v_tops) as q (word, top)
      join public.library_product_words w
        on w.word ~>=~ q.word
       and w.word ~<~ q.top
     group by w.product_id
    having count(distinct q.word)
           = (select count(distinct w2) from unnest(v_words) w2)
  )
  select p.id, p.code, p.name, p.photo_key, s.name, p.price_hint, p.search_key
    from found
    join public.library_products p on p.id = found.product_id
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
end $$;

revoke all on function public.library_browse(text, uuid, text, text, int) from public, anon;
grant execute on function public.library_browse(text, uuid, text, text, int) to authenticated, service_role;
