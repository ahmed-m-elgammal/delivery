-- 0330: the library is searched by any word in a name, not only by its start.
--
-- What was wrong. 0329 matched a folded prefix of search_key, which is the
-- Arabic name followed by the English one, so "جبنة" found every cheese and
-- "شيدر" found nothing - while a shopkeeper standing in front of the shelf types
-- the word he can see in the middle of the name. Ali asked for any word on
-- 25 Dec 2026, and asked for it without a scan: 94,772 products cannot be read
-- per keystroke on the free tier.
--
-- How it is done. One row per distinct word per product, in
-- library_product_words, with a text_pattern_ops index on the folded word. A
-- search is then a range in that index per word typed, and the products behind
-- it, so "شيدر" is the same kind of lookup "جبنة" already was. The words come
-- from the same fold the names use (menu_search_key, 0052), so جبنه and جبنة
-- are one word here too, and the English name contributes its own words.
--
-- Who keeps it true. A trigger on library_products, not the import: the import
-- (0327) is a migration that has already run on the test project and cannot be
-- rewritten, and a rule that lives in the table is a rule every later writer
-- keeps - the same reason 0325 put the shelf rule in a constraint trigger. The
-- backfill below fills the 94,772 rows that exist today, in one statement.
--
-- What does not change. The search is still a prefix of a word and not a
-- substring of one: "يدر" does not find "شيدر", because that would be a scan
-- again. The three-letter rule is the screen's (it does not ask before three
-- letters), and the page stays at 24. The add is untouched.

create table if not exists library_product_words (
  product_id uuid not null references library_products (id) on delete cascade,
  -- one folded word, as menu_search_key writes it: no harakat, no tatweel,
  -- alef and hamza bare, ta marbuta a ha
  word text not null,
  primary key (product_id, word),
  constraint library_product_words_word check (word <> '' and word !~ '\s')
);

comment on table library_product_words is
  'One folded word per row, per library product, so a search on any word in a name is an index range and not a scan (0330). Kept by a trigger on library_products.';

-- The index the whole search depends on: a prefix of a word is a range here.
create index if not exists library_product_words_word
  on library_product_words (word text_pattern_ops);

-- 1. who writes it, and when ------------------------------------------------

create or replace function library_words_of_product() returns trigger
language plpgsql security definer set search_path = public, pg_temp as $$
begin
  delete from library_product_words where product_id = new.id;
  insert into library_product_words (product_id, word)
  select distinct new.id, w
    from unnest(string_to_array(menu_search_key(coalesce(new.name ->> 'ar', '')
                                                || ' ' || coalesce(new.name ->> 'en', '')), ' ')) as w
   where w <> '';
  return null;
end $$;

drop trigger if exists library_products_words on library_products;
create trigger library_products_words
  after insert or update of name on library_products
  for each row execute function library_words_of_product();

-- 2. the rows that are already there ----------------------------------------

insert into library_product_words (product_id, word)
select distinct p.id, w
  from library_products p,
       unnest(string_to_array(p.search_key, ' ')) as w
 where w <> ''
on conflict do nothing;

-- 3. the search reads the words ---------------------------------------------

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

  return query
  select p.id, p.code, p.name, p.photo_key, s.name, p.price_hint, p.search_key
    from library_products p
    join library_product_sections m on m.product_id = p.id and m.is_primary
    join library_sections s on s.id = m.section_id
   where p.is_active
     and (p_section is null
          or exists (select 1 from library_product_sections f
                      where f.product_id = p.id and f.section_id = p_section))
     -- any word in either name, from the start of that word: a range in
     -- library_product_words_word per word typed, never a read of the products
     and (v_key = ''
          or p.id in (
               select w.product_id
                 from library_product_words w
                 join unnest(v_words) as q (word)
                   on w.word like replace(replace(replace(q.word, '\', '\\'), '%', '\%'), '_', '\_') || '%'
                group by w.product_id
               having count(distinct q.word)
                      = (select count(distinct w) from unnest(v_words) w)))
     and (p_after_key is null or p_after_code is null
          or (p.search_key, p.code) > (p_after_key, p_after_code))
   order by p.search_key, p.code
   limit v_limit;
end $$;

revoke all on function library_browse(text, uuid, text, text, int) from public, anon;
grant execute on function library_browse(text, uuid, text, text, int) to authenticated, service_role;

-- 4. who may read the words, and who may write them -------------------------

alter table library_product_words enable row level security;

-- a vendor reads the words through the browse function, on their own session,
-- so the same reader rule as the library itself answers here
create policy library_product_words_read on library_product_words
  for select to authenticated using (is_library_reader());
-- the trigger is the only writer, and it writes what the row says
create policy library_product_words_write on library_product_words
  for all to service_role using (true) with check (true);

revoke all on table library_product_words from public, anon, authenticated;
grant select on table library_product_words to anon, authenticated, service_role;
grant insert, update, delete on table library_product_words to service_role;

revoke all on function library_words_of_product() from public, anon, authenticated;
