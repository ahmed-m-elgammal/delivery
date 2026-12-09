-- 0152: the menu read says which section a pending move is sending an item to.
--
-- 0116 lets a vendor move an item to another section through the item_edits
-- queue, and the move lands only when an admin approves it. Until then the item
-- stays in the section customers still see it in, which is right, but the board
-- had nothing to say about where it had been sent: after a reload the card could
-- only read "waiting for approval", and the vendor had to remember the target.
--
-- This adds one column, pending_category_id: the target section of the item's
-- pending edit, or null when nothing is pending or the pending edit is not a
-- move (a price change, a rename, a removal). Additive in the sense that
-- matters - the arguments are the same and every existing column keeps its
-- meaning - but a function's return type cannot change in place, so it is
-- dropped and recreated, and its grants are restored the way 0118 did.
--
-- The cast is guarded by the same uuid pattern apply_live_item_edit uses, so a
-- malformed proposal that is sitting in the queue can never make the menu read
-- fail: it simply names no section.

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
           i.sort_order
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
         exists (select 1 from item_edits e where e.item_id = f.id and e.status = 'pending'),
         (select (e.proposed ->> 'category_id')::uuid
            from item_edits e
           where e.item_id = f.id
             and e.status = 'pending'
             and e.proposed ->> 'category_id'
                 ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
           order by e.submitted_at desc
           limit 1),
         (select n from counted)
    from filtered f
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
