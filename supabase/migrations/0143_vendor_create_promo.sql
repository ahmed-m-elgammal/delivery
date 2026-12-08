-- 0143: a vendor creates its own promo code, as a draft.
--
-- 0141 gave a vendor the switch and 0142 gave the admin the decision, but a
-- vendor code still had to be inserted by hand: admin_create_promo (0067)
-- writes a platform code, and the vendor screen had no way to make one. Ali's
-- instruction is that "wire it up" means a vendor can create a code, so this is
-- that half of the lifecycle: create a draft, submit it, the admin approves it.
--
-- The code is created at status 'draft' and cannot be created live. The vendor
-- then switches it on, which submits it (0141), and the admin decides (0142).
-- approved_by stays null here: the vendor does not approve its own code.
--
-- The field rules are the admin's, not a second copy of them: admin_promo_check
-- (0067) is called and its 'admin_promos:<code>' refusals are re-raised as
-- 'vendor_promo:<code>', so a rule change lands on both sides at once and the
-- vendor screen keeps one error family to localize.
--
-- Errors are P0001 with 'vendor_promo:<code>':
--   not_signed_in, not_your_promo, promo_code_invalid, promo_code_taken,
--   promo_applies_invalid, promo_type_invalid, promo_value_invalid,
--   promo_dates_invalid, promo_products_only
--
-- promo_products_only is the scope rule 0142 enforces at approval: a vendor code
-- is products-only, because the delivery half of a vendor discount has no
-- booking behind it yet (0040 prices the fee with no vendor check, and 0105
-- books promo_cost only for a platform-funded promo). Refusing it here means a
-- vendor is told at the form, not days later by a rejected submission.

create or replace function vendor_create_promo(
  p_branch_id uuid,
  p_code text,
  p_discount_type text,
  p_applies_to text,
  p_value numeric,
  p_starts_at timestamptz,
  p_expires_at timestamptz
) returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_vendor uuid;
  v_code text := btrim(coalesce(p_code, ''));
  v_id uuid;
begin
  v_vendor := vendor_promos_guard(p_branch_id);
  begin
    -- one validator for both sides; the prefix is the only thing that changes
    perform admin_promo_check(v_code, p_applies_to, p_discount_type, p_value,
                              null, null, p_starts_at, p_expires_at, 'single_use');
  exception when sqlstate 'P0001' then
    raise exception using errcode = 'P0001',
      message = replace(sqlerrm, 'admin_promos:', 'vendor_promo:');
  end;
  -- products-only, the same rule 0142 applies at approval
  if p_applies_to <> 'products' or p_discount_type = 'free_delivery' then
    raise exception using errcode = 'P0001', message = 'vendor_promo:promo_products_only';
  end if;
  if exists (select 1 from promos where upper(code) = upper(v_code)) then
    raise exception using errcode = 'P0001', message = 'vendor_promo:promo_code_taken';
  end if;

  begin
    insert into promos (code, source, vendor_id, applies_to, discount_type, value,
                        starts_at, expires_at, reuse_mode, status, approved_by, funded_by)
    values (v_code, 'vendor', v_vendor, p_applies_to, p_discount_type, p_value,
            p_starts_at, p_expires_at, 'single_use', 'draft', null, 'vendor')
    returning id into v_id;
  exception when unique_violation then
    raise exception using errcode = 'P0001', message = 'vendor_promo:promo_code_taken';
  end;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'vendor_create_promo', 'promos', v_id::text,
          jsonb_build_object('code', v_code, 'vendor_id', v_vendor,
                             'discount_type', p_discount_type, 'value', p_value,
                             'expires_at', p_expires_at));
  return v_id;
end;
$$;

revoke execute on function vendor_create_promo(uuid, text, text, text, numeric,
                                               timestamptz, timestamptz) from public, anon;
grant execute on function vendor_create_promo(uuid, text, text, text, numeric,
                                              timestamptz, timestamptz) to authenticated;
