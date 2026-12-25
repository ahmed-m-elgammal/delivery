-- 0331: the library's add: one product, into a shop's own menu, as a proposal.
--
-- The plan's rule (plan-item-library-v1, section 5) and Ali's answer on 25 Dec
-- 2026: a library add goes through the approval queue like any other new item,
-- so the row this writes is an item_edits row with no item, which is exactly
-- what approve_item_edit (0170) already turns into an item. Nothing about
-- approval changes and nothing goes live here.
--
-- The screen sends two things: the code and the price. Everything else is read
-- from the library row by the server - the name in both languages, the shelf it
-- goes into and the photo key - so nothing a phone sends can change a name, move
-- a product to another shelf or point at another picture. 0328's read is the
-- read: a code that is not in the library, and a product the import has switched
-- off, are refused here as they are there.
--
-- The photo travels as photo_ref, the key 0170 already stores into
-- items.image_key at approval, and 0326 already accepts a library key for any
-- vendor. A product with no picture sends no photo_ref and the item is approved
-- without one.
--
-- What it refuses, and the codes the screen words:
--   * a caller who is not staff of that vendor: 42501
--   * no code, or no price, or a price that is not whole piasters zero or more
--   * the same product already waiting in this shop's queue:
--     library_add:already_pending:LIB-000117 - a second tap is not a second
--     item, and the vendor cannot withdraw the first row
--   * a retired product, and a code that is not in the library: 0328's own
--     refusals, passed through unchanged.
--
-- Security definer, like the other vendor doors (0320), because the shape of the
-- row is the whole point: the membership check below is what stands in for the
-- policy, and the row is built here rather than trusted from the client.

create or replace function library_add_to_menu(
  p_vendor_id uuid,
  p_code text,
  p_price bigint
) returns uuid
language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_code text := upper(btrim(coalesce(p_code, '')));
  v_src record;
  v_edit_id uuid;
begin
  if not is_vendor_member(p_vendor_id) then
    raise exception 'library_add:not_allowed' using errcode = '42501';
  end if;
  if v_code = '' then
    raise exception 'library_add:code_required' using errcode = 'P0001';
  end if;
  if p_price is null or p_price < 0 then
    raise exception 'library_add:price_invalid' using errcode = 'P0001';
  end if;

  -- the row the copy uses, read by the door that already answers for it: an
  -- unknown code and a retired product are refused there, by name
  select * into v_src from library_copy_source(v_code);

  if exists (select 1 from item_edits e
              where e.vendor_id = p_vendor_id
                and e.status = 'pending'
                and e.item_id is null
                and e.proposed ->> 'library_code' = v_code) then
    raise exception 'library_add:already_pending:%', v_code using errcode = 'P0001';
  end if;

  insert into item_edits (vendor_id, item_id, proposed, status, submitted_by)
  values (p_vendor_id, null,
          jsonb_build_object(
            'name', v_src.name,
            'category', v_src.section_name,
            'variants', jsonb_build_array(jsonb_build_object('price', p_price)),
            'photo_ref', v_src.photo_key,
            -- the library row this came from, so a second tap is refused and
            -- the approvals screen can say where the item came from
            'library_code', v_code),
          'pending', auth.uid())
  returning id into v_edit_id;

  return v_edit_id;
end $$;

revoke all on function library_add_to_menu(uuid, text, bigint) from public, anon;
grant execute on function library_add_to_menu(uuid, text, bigint) to authenticated, service_role;
