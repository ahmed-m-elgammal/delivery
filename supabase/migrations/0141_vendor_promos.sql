-- 0141: the vendor's own promos, read and switched from the dashboard.
--
-- /promos/ was the PROMOS fixture: five invented codes and switches that only
-- changed local state, with the "Demo data" pill on, because there was no
-- vendor-side promo function at all, only the admin's four (0067). Ali's
-- instruction is to wire the screen up, not to delete it.
--
-- Read. vendor_promos_list(branch) returns the caller's vendor's own promos
-- with where each stands and how many orders used it. The branch is how the
-- caller's vendor is resolved, the same way vendor_board and
-- vendor_order_history do it, so one call serves both branches of a two-branch
-- vendor; the promos themselves are vendor-wide (0009 has no branch column).
--
-- Switch. rules-v1 2.1 and 13.4 and tasks 4.8: a vendor promo goes live only
-- after Marketak approves it. So "on" submits a draft for approval
-- (draft -> pending) and never writes 'active'; only the admin side approves.
-- "Off" takes an active code back to draft and clears approved_by, so a
-- switched-off code cannot come back live without a second approval. A code
-- whose last day has passed cannot be submitted, because nothing would honour
-- it.
--
-- Scoping. promos_read (0018) already lets vendor staff read their own rows;
-- these functions are security definer with the same membership check, so the
-- read and the write are scoped to the caller's vendor twice over. Vendors get
-- no insert or update policy on promos, so this function is the only way a
-- vendor can change one.
--
-- Errors are P0001 with 'vendor_promo:<code>', the convention the other vendor
-- functions use (0058), so the screen localizes by code:
--   not_signed_in, not_your_promo, promo_not_found, wrong_state, promo_expired
-- An unknown promo id and another vendor's promo answer alike: no id probing.

create or replace function vendor_promos_guard(p_branch_id uuid) returns uuid
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_vendor uuid;
begin
  if (select auth.uid()) is null then
    raise exception using errcode = 'P0001', message = 'vendor_promo:not_signed_in';
  end if;
  select vendor_id into v_vendor from vendor_branches where id = p_branch_id;
  if v_vendor is null or not is_vendor_member(v_vendor) then
    raise exception using errcode = 'P0001', message = 'vendor_promo:not_your_promo';
  end if;
  return v_vendor;
end;
$$;

-- The screen's read. A day is the Cairo calendar day the vendor works on, as a
-- plain date, so the screen compares it with a day string and nothing has to
-- parse a timestamp in the browser.
create or replace function vendor_promos_list(p_branch_id uuid) returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_vendor uuid := vendor_promos_guard(p_branch_id);
begin
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', p.id,
             'code', p.code,
             'applies_to', p.applies_to,
             'discount_type', p.discount_type,
             'value', p.value,
             'max_discount', p.max_discount,
             'total_limit', p.total_limit,
             'starts_at', (p.starts_at at time zone 'Africa/Cairo')::date,
             'expires_at', (p.expires_at at time zone 'Africa/Cairo')::date,
             'status', p.status,
             'approved_by_name', a.display_name,
             'redemptions', coalesce(u.uses, 0))
           order by p.created_at desc, p.id)
      from promos p
      left join users a on a.id = p.approved_by
      left join (select promo_id, count(*) as uses
                   from promo_uses group by promo_id) u on u.promo_id = p.id
     where p.vendor_id = v_vendor and p.source = 'vendor'), '[]'::jsonb);
end;
$$;

create or replace function vendor_set_promo_active(p_promo_id uuid, p_active boolean)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := (select auth.uid());
  v_promo promos%rowtype;
  v_status text;
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'vendor_promo:not_signed_in';
  end if;
  select * into v_promo from promos where id = p_promo_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'vendor_promo:promo_not_found';
  end if;
  if v_promo.source <> 'vendor' or v_promo.vendor_id is null
     or not is_vendor_member(v_promo.vendor_id) then
    raise exception using errcode = 'P0001', message = 'vendor_promo:not_your_promo';
  end if;

  if p_active then
    if v_promo.status <> 'draft' then
      raise exception using errcode = 'P0001', message = 'vendor_promo:wrong_state';
    end if;
    if now() >= v_promo.expires_at then
      raise exception using errcode = 'P0001', message = 'vendor_promo:promo_expired';
    end if;
    v_status := 'pending';
  else
    if v_promo.status <> 'active' then
      raise exception using errcode = 'P0001', message = 'vendor_promo:wrong_state';
    end if;
    v_status := 'draft';
  end if;

  update promos
     set status = v_status,
         approved_by = case when p_active then approved_by else null end
   where id = p_promo_id;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'vendor_set_promo_active', 'promos', p_promo_id::text,
          jsonb_build_object('active', p_active, 'from', v_promo.status, 'to', v_status));
end;
$$;

revoke all on function vendor_promos_guard(uuid) from public, anon, authenticated;

revoke execute on function vendor_promos_list(uuid) from public, anon;
grant execute on function vendor_promos_list(uuid) to authenticated;

revoke execute on function vendor_set_promo_active(uuid, boolean) from public, anon;
grant execute on function vendor_set_promo_active(uuid, boolean) to authenticated;
