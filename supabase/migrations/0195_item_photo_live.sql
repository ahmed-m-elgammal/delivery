-- 0195: an item's own picture goes live at once, like the vendor's logo.
--
-- 0194 built the per-item picture through the approval queue: the vendor
-- uploaded one picture of a dish, the dashboard queued it as
-- item_edits.proposed.photo_ref, and an admin's approval wrote items.image_key.
-- Ali's answer (16 Dec 2026, through main): live straight away, like the logo
-- and the cover, and not through the queue. A picture is not a price, and a
-- vendor who has photographed forty dishes should not be waiting on forty rows.
--
-- So this is 0189's shape, for an item instead of a vendor row: one function,
-- security definer, and no update policy anywhere. set_item_photo checks the
-- caller is a member of the item's own vendor, checks the key is one this
-- gateway could have written for that same vendor (menu_photo_key_of_vendor,
-- 0168), writes items.image_key and answers what it wrote. A key filed under
-- another vendor is refused, so one vendor can never point an item at another
-- vendor's picture, and p_key null or empty clears the slot, which is how an
-- item goes back to the placeholder.
--
-- Errors are P0001 with 'vendor_item_photo:<code>' so the dashboard maps a code
-- to a localized line and never shows server text:
--   not_signed_in, item_not_found, not_your_item, invalid_key
--
-- What this does not do: it does not take photo_ref out of the live-edit
-- vocabulary (0169). A row queued by a build from before this change is still
-- applied by apply_live_item_edit, and an admin still sees it in the queue.
-- Closing that path is a separate decision, not this one.

create or replace function set_item_photo(
  p_item_id uuid,
  p_key text
) returns text
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_vendor uuid;
  v_key text;
begin
  if (select auth.uid()) is null then
    raise exception 'vendor_item_photo:not_signed_in' using errcode = 'P0001';
  end if;

  select i.vendor_id into v_vendor
    from items i
   where i.id = p_item_id and i.deleted_at is null;
  if v_vendor is null then
    raise exception 'vendor_item_photo:item_not_found' using errcode = 'P0001';
  end if;
  if not is_vendor_member(v_vendor) then
    raise exception 'vendor_item_photo:not_your_item' using errcode = 'P0001';
  end if;

  v_key := nullif(btrim(coalesce(p_key, '')), '');
  -- the only shape the gateway writes, filed under this item's own vendor
  if v_key is not null and not menu_photo_key_of_vendor(v_key, v_vendor) then
    raise exception 'vendor_item_photo:invalid_key' using errcode = 'P0001';
  end if;

  update items set image_key = v_key where id = p_item_id;
  return v_key;
end $$;

revoke execute on function set_item_photo(uuid, text) from public;
do $grants$ begin
  if exists (select 1 from pg_roles where rolname = 'anon') then
    revoke execute on function set_item_photo(uuid, text) from anon;
  end if;
  if exists (select 1 from pg_roles where rolname = 'authenticated') then
    grant execute on function set_item_photo(uuid, text) to authenticated;
  end if;
end $grants$;
