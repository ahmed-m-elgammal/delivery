-- 0337: an item that already exists takes its picture from the library.
--
-- What was already true, and why this file is small. Since 0326 a stored photo
-- key may be one of ours - library/<product>/<file>.webp - and set_item_photo
-- accepts it through the same door an upload uses, live at once, because a
-- picture is not a price (Ali, 16 Dec 2026). The gateway already answers a
-- library key on both routes: /library/... for the picker and /menu/library/...
-- for a shop item's tile (0326, 0331). So the reference resolves on the server
-- for both apps and neither client needs a branch: the item holds one key and
-- the app builds one URL from it.
--
-- What this file changes. menu_photo_key_of_vendor compared the key's second
-- segment to the vendor's id with a cast to uuid, and a key that is neither a
-- menu key nor a library key - "library/not-a-uuid/x.webp" - reached that cast
-- and raised 22P02 instead of the door's own refusal. A vendor typing a bad key
-- (or a client sending one) got a database error where the screen words
-- "invalid". The cast is guarded now: a segment that is not a uuid simply does
-- not match this vendor, and the caller raises its own refusal as before.
--
-- What it cannot do. Nothing here reads, writes or copies a picture. An item
-- holds a reference to a library product's key, so a corrected library photo
-- fixes every shop pointing at it, and an item's name and price are untouched by
-- any path in this file.

create or replace function menu_photo_key_of_vendor(p_key text, p_vendor_id uuid)
returns boolean
language sql immutable set search_path = public, pg_temp as $$
  select menu_photo_key_ok(p_key)
     and (p_key is null
          -- our photo of a product: the same picture is every vendor's to add
          or library_photo_key_ok(p_key)
          -- this vendor's own upload. The shape is checked first, so the cast
          -- only ever sees a uuid: without that guard a key like
          -- library/not-a-uuid/x.webp raised 22P02 instead of being refused.
          or (menu_photo_key_ok(p_key) and split_part(p_key, '/', 2)::uuid = p_vendor_id))
$$;

comment on function menu_photo_key_of_vendor(text, uuid) is
  'True for a key this vendor may store on its own item: its own menu photo, or a library product''s photo (0326). The uuid cast is guarded (0337) so a malformed key is refused rather than raising 22P02.';
