-- 0142: the admin's side of a vendor promo: see the submissions, approve or
-- reject them.
--
-- 0141 gives a vendor exactly one way to move a code: draft -> pending. Without
-- a decision on this side, a submitted code sits at pending for ever and the
-- vendor's screen promises an approval that nobody can give.
--
-- Why this is not admin_promos_list: that list is the platform's own codes
-- (0067 filters source = 'platform'), and it is the list the admin edits and
-- switches. A vendor's submission is a different thing on the screen, so it has
-- its own read. The platform functions keep refusing vendor rows
-- (admin_promos:promo_not_platform), which is still right: editing a vendor's
-- code is not the admin's to do, only deciding it.
--
-- Decide, never edit: approving sets status 'active' and records who approved
-- it, rejecting sets 'rejected' and records the decision in audit_log only,
-- because approved_by must not name an approver who refused. Neither function
-- takes a status from the caller, and neither can touch a row that is not
-- waiting: a code already decided answers promo_not_pending.
--
-- A pending code whose last day passed while it waited cannot be approved,
-- because nothing would honour it; it answers promo_expired and the admin
-- rejects it instead.
--
-- A vendor code is products-only. price_promo (0040) scopes the products base
-- by vendor but computes the delivery half from the fee with no vendor check,
-- and 0105 pays the rider from the original fee while booking promo_cost only
-- for a platform-funded promo: a live vendor delivery code would discount a fee
-- nobody pays for and leave that order short by the discount. Until a
-- vendor-funded delivery discount has a booking, approval refuses one.
--
-- Errors are P0001 with 'admin_promos:<code>', the same family 0067 uses:
--   not_signed_in, not_admin, promo_not_found, promo_not_vendor,
--   promo_not_pending, promo_expired, promo_products_only

-- Every vendor code, the ones waiting on a decision first, then newest.
create or replace function admin_vendor_promos() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  perform admin_promos_guard();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', p.id,
             'code', p.code,
             'vendorName', v.name,
             'appliesTo', p.applies_to,
             'discountType', p.discount_type,
             'value', p.value,
             'maxDiscount', p.max_discount,
             'totalLimit', p.total_limit,
             'startsAt', p.starts_at,
             'expiresAt', p.expires_at,
             'status', p.status,
             'approvedByName', a.display_name,
             'uses', coalesce(u.uses, 0),
             'discountGiven', coalesce(u.amount, 0))
           order by (p.status = 'pending') desc, p.created_at desc, p.id)
      from promos p
      join vendors v on v.id = p.vendor_id
      left join users a on a.id = p.approved_by
      left join (select promo_id, count(*) as uses, sum(amount) as amount
                   from promo_uses group by promo_id) u on u.promo_id = p.id
     where p.source = 'vendor'), '[]'::jsonb);
end;
$$;

-- One row of a vendor's submission, locked, or the reason it cannot be decided.
create or replace function admin_vendor_promo_check(p_promo_id uuid) returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_promo promos%rowtype;
begin
  select * into v_promo from promos where id = p_promo_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_not_found';
  end if;
  if v_promo.source <> 'vendor' then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_not_vendor';
  end if;
  if v_promo.status <> 'pending' then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_not_pending';
  end if;
end;
$$;

create or replace function admin_approve_vendor_promo(p_promo_id uuid)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_promos_guard();
  v_promo promos%rowtype;
begin
  perform admin_vendor_promo_check(p_promo_id);
  select * into v_promo from promos where id = p_promo_id;
  -- products-only: the delivery half of a vendor code has no booking behind it
  if v_promo.applies_to <> 'products' or v_promo.discount_type = 'free_delivery' then
    raise exception using errcode = 'P0001',
      message = 'admin_promos:promo_products_only';
  end if;
  if now() >= v_promo.expires_at then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_expired';
  end if;
  update promos set status = 'active', approved_by = v_uid where id = p_promo_id;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_approve_vendor_promo', 'promos', p_promo_id::text,
          jsonb_build_object('code', v_promo.code, 'vendor_id', v_promo.vendor_id,
                             'from', v_promo.status, 'to', 'active'));
end;
$$;

create or replace function admin_reject_vendor_promo(p_promo_id uuid)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_promos_guard();
  v_promo promos%rowtype;
begin
  perform admin_vendor_promo_check(p_promo_id);
  select * into v_promo from promos where id = p_promo_id;
  -- approved_by stays null: nobody approved this code
  update promos set status = 'rejected', approved_by = null where id = p_promo_id;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_reject_vendor_promo', 'promos', p_promo_id::text,
          jsonb_build_object('code', v_promo.code, 'vendor_id', v_promo.vendor_id,
                             'from', v_promo.status, 'to', 'rejected'));
end;
$$;

revoke all on function admin_vendor_promo_check(uuid) from public, anon, authenticated;

revoke execute on function admin_vendor_promos() from public, anon;
grant execute on function admin_vendor_promos() to authenticated;

revoke execute on function admin_approve_vendor_promo(uuid) from public, anon;
grant execute on function admin_approve_vendor_promo(uuid) to authenticated;

revoke execute on function admin_reject_vendor_promo(uuid) from public, anon;
grant execute on function admin_reject_vendor_promo(uuid) to authenticated;
