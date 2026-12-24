-- 0326: a library photo is a photo this system stored, and no menu key gets any
-- looser for it.
--
-- The problem this solves (plan section 3). menu_photo_key_ok (0168) accepts
-- only menus/<vendor>/<uuid>.<ext>, and the approval path checks a proposed
-- picture against the vendor's own folder (menu_photo_key_of_vendor). A library
-- product's picture is neither: it lives at library/<product>/<file>.webp,
-- because it is our photo of a product and not a shop's photo of its menu. So
-- the moment a vendor adds a library product, the copy carries that key and the
-- approval path would refuse it with "photo_ref must be a stored menu photo
-- key".
--
-- The fix is one branch in each of the two checks, and it is a widening only:
--
--   * menu_photo_key_ok accepts a library key as well as a menu key. Everything
--     it accepted before, it still accepts.
--   * menu_photo_key_of_vendor accepts a library key for every vendor, because
--     the object is ours and not another shop's, and still refuses another
--     vendor's menu key exactly as it did.
--
-- What does not get looser: a vendor still cannot attach a key that is not a
-- stored photo, still cannot attach another vendor's menu photo, and cannot
-- reach outside the two shapes (no traversal, no other prefix, no other
-- extension). A library key is accepted by shape alone, which is the point: it
-- names our product, and every vendor is allowed the same picture of it.
--
-- The key shape is library/<library product uuid>/<photo uuid>.webp. The photo
-- id is fresh on every upload, which is what makes a replacement safe: a new
-- object under a new name, so a copy a vendor already holds keeps the picture it
-- was given (plan section 3).
--
-- The library's own column carries the same check, so a bad key cannot be
-- stored by the import either, and photo_key stays nullable: a product with no
-- photo is legal and draws the shared placeholder (plan section 3).

create or replace function library_photo_key_ok(p_key text) returns boolean
language sql immutable set search_path = public, pg_temp as $$
  select p_key is null
      or p_key ~ '^library/[0-9a-f-]{36}/[0-9a-f-]{36}\.webp$'
$$;

create or replace function menu_photo_key_ok(p_key text) returns boolean
language sql immutable set search_path = public, pg_temp as $$
  select p_key is null
      or p_key ~ '^menus/[0-9a-f-]{36}/[0-9a-f-]{36}\.(jpg|png|webp)$'
      or library_photo_key_ok(p_key)
$$;

create or replace function menu_photo_key_of_vendor(p_key text, p_vendor_id uuid)
returns boolean
language sql immutable set search_path = public, pg_temp as $$
  select menu_photo_key_ok(p_key)
     and (p_key is null
          -- our photo of a product: the same picture is every vendor's to add
          or library_photo_key_ok(p_key)
          or split_part(p_key, '/', 2)::uuid = p_vendor_id)
$$;

alter table library_products
  add constraint library_products_photo_key
  check (photo_key is null or library_photo_key_ok(photo_key));

-- library_photo_key_ok keeps the default grant (PUBLIC may execute) because
-- menu_photo_key_ok already has it: it answers a question about a string and
-- holds nothing. The two functions that moved are re-granted exactly as 0168
-- left them, so the recorded function surface changes by one line and by
-- nothing else.
revoke all on function menu_photo_key_ok(text) from public, anon, authenticated;
grant execute on function menu_photo_key_ok(text) to public;
revoke all on function menu_photo_key_of_vendor(text, uuid) from public, anon, authenticated;
