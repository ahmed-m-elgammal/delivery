-- 0328: what a vendor's add reads, and the refusal a retired product gets.
--
-- The plan's rule (section 5): the screen never supplies the row. It sends the
-- code, the price and the shelf it wants; the server reads the name, the photo
-- key and the shelf from its own copy. This function is that read: one code in,
-- the fields the copy will use out, or a refusal.
--
-- Why it is separate from the add itself. Whether a library add goes live at
-- once or waits for approval is Ali's open decision (plan section 6, options A
-- and B), and it changes where the item row is written, not what is copied. The
-- read is the same either way, so it is written, tested and settled now, and the
-- half that writes an item waits for his answer.
--
-- What it refuses, and why the wording matters:
--   * a code that is not in the library: library_copy:unknown_product
--   * a product the import has switched off: library_copy:product_retired. This
--     is the guard the plan asks for - a vendor holding a stale screen cannot
--     add a product we have withdrawn, and the copy function is where that is
--     decided, not the screen.
--   * a caller who is not a vendor or an admin: 42501, the same refusal shape
--     the rest of the app uses for "not yours".
--
-- It is security invoker on purpose: a vendor can already read the library
-- through 0325's policy, so there is no reason for a definer function to read
-- it on their behalf, and nothing here widens what a caller may see.

create or replace function library_copy_source(p_code text)
returns table (
  product_id uuid,
  code text,
  name jsonb,
  photo_key text,
  price_hint bigint,
  section_id uuid,
  section_name jsonb
)
language plpgsql stable set search_path = public, pg_temp as $$
declare
  v_code text := upper(btrim(coalesce(p_code, '')));
  v_row record;
begin
  if not is_library_reader() then
    raise exception 'library_copy:not_allowed' using errcode = '42501';
  end if;
  if v_code = '' then
    raise exception 'library_copy:code_required' using errcode = 'P0001';
  end if;

  select p.id as product_id, p.code, p.name, p.photo_key, p.price_hint,
         p.is_active, s.id as section_id, s.name as section_name
    into v_row
    from library_products p
    join library_product_sections m on m.product_id = p.id and m.is_primary
    join library_sections s on s.id = m.section_id
   where p.code = v_code;

  if not found then
    raise exception 'library_copy:unknown_product:%', v_code using errcode = 'P0001';
  end if;
  if not v_row.is_active then
    raise exception 'library_copy:product_retired:%', v_code using errcode = 'P0001';
  end if;

  return query select v_row.product_id, v_row.code, v_row.name, v_row.photo_key,
                      v_row.price_hint, v_row.section_id, v_row.section_name;
end $$;

revoke all on function library_copy_source(text) from public, anon;
grant execute on function library_copy_source(text) to authenticated, service_role;
