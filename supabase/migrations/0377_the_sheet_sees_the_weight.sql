-- 0377: the item sheet can see an item's weight.
--
-- 0376 lets a live item become a weighed one, and 0373 lets a new one be made
-- that way. Neither reaches the dashboard until the sheet knows what the item
-- already is: vendor_menu_page (0194) returns the name, availability,
-- preparation, picture and variants, and nothing about weight, so the sheet
-- would open a weighed item as a plain one and its next save would quietly ask
-- for the piece price.
--
-- Three columns join the row: sold_by_weight, price_per_kg, and weight_options
-- as [{grams}] in the vendor's order. Nothing else about the page changes - in
-- particular this file does not re-declare 0194's photo allowance, which the
-- first draft carried as a verbatim copy of the file it was derived from: a
-- by-weight migration re-opening another feature's grants is how a grant gets
-- loosened later without anyone reading it (reviewer fault B1).

drop function if exists vendor_menu_page(uuid, uuid, text, int, uuid, int);

create or replace function vendor_menu_page(
  p_vendor_id uuid,
  p_category_id uuid default null,
  p_query text default null,
  p_after_sort int default null,
  p_after_id uuid default null,
  p_limit int default 8
) returns table (
  id uuid, category_id uuid, name jsonb, is_available boolean,
  needs_preparation boolean, sort_order int,
  variants jsonb, has_pending_edit boolean, pending_category_id uuid,
  image_key text, pending_photo_key text, pending_photo_removed boolean,
  sold_by_weight boolean, price_per_kg bigint, weight_options jsonb,
  total bigint
)
language plpgsql stable set search_path = public as $$
declare
  v_key text := btrim(menu_search_key(p_query));
begin
  if not (is_vendor_member(p_vendor_id) or is_admin()) then
    raise exception 'vendor_menu_page:not_allowed' using errcode = '42501';
  end if;
  return query
  with filtered as (
    select i.id, i.category_id, i.name, i.is_available, i.needs_preparation,
           i.sort_order, i.image_key, i.sold_by_weight, i.price_per_kg
      from items i
     where i.vendor_id = p_vendor_id
       and i.deleted_at is null
       and (p_category_id is null or i.category_id = p_category_id)
       and (v_key = ''
            or strpos(menu_search_key(i.name ->> 'ar'), v_key) > 0
            or strpos(menu_search_key(i.name ->> 'en'), v_key) > 0)
  ), counted as (select count(*) as n from filtered)
  select f.id, f.category_id, f.name, f.is_available, f.needs_preparation,
         f.sort_order,
         (select coalesce(jsonb_agg(jsonb_build_object(
                   'id', v.id, 'label', v.label, 'price', v.price, 'is_available', v.is_available)
                   order by v.sort_order, v.id), '[]'::jsonb)
            from item_variants v where v.item_id = f.id),
         pe.proposed is not null,
         case when pe.proposed ->> 'category_id'
                   ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
              then (pe.proposed ->> 'category_id')::uuid end,
         f.image_key,
         case when pe.proposed ->> 'photo_ref'
                   ~* '^menus/[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpg|png|webp)$'
              then pe.proposed ->> 'photo_ref' end,
         coalesce(pe.proposed ? 'photo_ref'
                  and jsonb_typeof(pe.proposed -> 'photo_ref') = 'null', false),
         f.sold_by_weight,
         f.price_per_kg,
         (select coalesce(jsonb_agg(jsonb_build_object('grams', w.grams)
                                    order by w.sort_order, w.id), '[]'::jsonb)
            from weight_options w where w.item_id = f.id),
         (select n from counted)
    from filtered f
    left join lateral (
      select e.proposed
        from item_edits e
       where e.item_id = f.id and e.status = 'pending'
       order by e.submitted_at desc
       limit 1) pe on true
   where p_after_id is null or (f.sort_order, f.id) > (p_after_sort, p_after_id)
   order by f.sort_order, f.id
   limit greatest(1, least(coalesce(p_limit, 8), 50));
end $$;

-- the dropped function took its grants with it: signed-in callers only, never
-- anonymous
revoke execute on function vendor_menu_page(uuid, uuid, text, int, uuid, int) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function vendor_menu_page(uuid, uuid, text, int, uuid, int) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function vendor_menu_page(uuid, uuid, text, int, uuid, int) to authenticated;
  end if;
end $grants$;
