-- 0333: the search reads the words index, and the page is built from the
-- products the search found.
--
-- What was wrong. 0330 matches a typed word against library_product_words with
-- `w.word like q.word || '%'`. The pattern is built from a joined row, so it is
-- not a constant at plan time, and the planner cannot turn it into a range: on
-- production the search read all 570k word rows with the reader check evaluated
-- per row, ran past the project's statement timeout, and the sheet answered
-- "المكتبة ماتحملتش" to a shopkeeper typing شيدر. Captured on
-- marketak-dashboard-prod on 25 Dec 2026: POST /rest/v1/rpc/library_browse
-- answered 500 with 57014 "canceling statement due to statement timeout". The
-- index built for this (library_product_words_word, text_pattern_ops) was never
-- touched by that predicate.
--
-- What this changes. Two things, and both are needed - the first alone is
-- worse than the bug:
--
--   1. The word match becomes a range in that index: `w.word ~>=~ q.word and
--      w.word ~<~ q.word || chr(1114111)`. The upper bound is the last code
--      point, so every word that starts with the typed word is inside it and
--      nothing else is. A prefix of a word is still the rule (يدر does not find
--      شيدر), exactly as 0330 wrote it.
--   2. The products the search found drive the page: the matching ids are
--      materialized first, and the 24 cards are read from those. Without this,
--      the planner keeps 0329's shape - walk library_products_page in page
--      order and ask, row by row, whether the product is in the match - and
--      with a match that is a range instead of a scan it chooses a nested loop
--      that compares every product against every match.
--
-- Measured locally (tools/db_local.mjs, 256 migrations, 94,682 products and
-- 890,010 word rows - the real table shape with synthetic names, one typed word
-- that matches 9,468 products, 24 asked for, same session, same statement):
--
--   as it is today (like)                 950 ms   index only scan of every
--                                                  word row, 880,542 join
--                                                  filter misses
--   range only, still p.id in (...)     57,048 ms   the words index is used
--                                                  (bitmap scan, 4.9 ms) and
--                                                  then 224,252,373 rows are
--                                                  compared in a nested loop
--   range, matches materialized first      221 ms   bitmap index scan on
--                                                  library_product_words_word,
--                                                  merge join to the products,
--                                                  top-N sort of the page
--
-- Not a production benchmark, and the numbers are a local engine's; what they
-- settle is the shape, and that the index is the one the search reads.
--
-- What does not change. The answer: same rows, same order, same page size of
-- 24, same keyset cursor, same shelf filter, same reader check, same refusal
-- for anyone who is not a vendor or an admin. The opening page - no word typed
-- - keeps 0332's ordered index scan and never builds a match set at all. No
-- table, no column, no row, no trigger and no policy changes; only the body of
-- one function, and only the branch that has a word in it.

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
  v_key text := coalesce(btrim(menu_search_key(p_query)), '');
  -- the words the shopkeeper typed, folded. Every one of them has to find a
  -- word of the product: "جبنة قديمة" is two words and both are in the name,
  -- so the answer is a product that carries both, never a product that carries
  -- either.
  v_words text[] := array(select w from unnest(string_to_array(v_key, ' ')) w where w <> '');
  v_limit int := least(greatest(coalesce(p_limit, 24), 1), 24);
begin
  if not is_library_reader() then
    raise exception 'library_browse:not_allowed' using errcode = '42501';
  end if;

  -- 1. no word typed: the page in its own order, which is 0332's index scan
  if v_key = '' then
    return query
    select p.id, p.code, p.name, p.photo_key, s.name, p.price_hint, p.search_key
      from library_products p
      join library_product_sections m on m.product_id = p.id and m.is_primary
      join library_sections s on s.id = m.section_id
     where p.is_active
       and (p_section is null
            or exists (select 1 from library_product_sections f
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
      from library_product_words w
      join unnest(v_words) as q (word)
        -- a prefix of a word is a range in the text_pattern_ops index
        on w.word ~>=~ q.word
       and w.word ~<~ (q.word || chr(1114111))
     group by w.product_id
    having count(distinct q.word)
           = (select count(distinct w2) from unnest(v_words) w2)
  )
  select p.id, p.code, p.name, p.photo_key, s.name, p.price_hint, p.search_key
    from found
    join library_products p on p.id = found.product_id
    join library_product_sections m on m.product_id = p.id and m.is_primary
    join library_sections s on s.id = m.section_id
   where p.is_active
     and (p_section is null
          or exists (select 1 from library_product_sections f
                      where f.product_id = p.id and f.section_id = p_section))
     and (p_after_key is null or p_after_code is null
          or (p.search_key, p.code) > (p_after_key, p_after_code))
   order by p.search_key, p.code
   limit v_limit;
end $$;

revoke all on function library_browse(text, uuid, text, text, int) from public, anon;
grant execute on function library_browse(text, uuid, text, text, int) to authenticated, service_role;
