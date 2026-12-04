-- 0067: platform promos on real data.
--
-- The promo screen still reads a fixture, and nothing but the launch seed
-- (0041) ever wrote a promos row, so a code Ali wants to run needs a hand
-- written insert. These four functions are the admin's side of the screen:
-- list the platform promos, create one, edit one, switch one off and on.
--
-- Platform promos only (rules-v1 2.1: a platform promo is Ali's). A vendor
-- promo needs Ali's approval before it goes live, which is its own screen and
-- its own decision, so these functions refuse a vendor row rather than quietly
-- editing someone else's offer.
--
-- A new platform promo goes live at once: it is Ali's own code, there is
-- nobody to approve it, and approved_by records who created it. Switching one
-- off puts it back to draft, the same way the vendor screen's switch works, so
-- it can be switched on again while its period lasts.
--
-- Money stays server-side: a percent is numeric so 12.5 works, a fixed
-- discount is whole piasters like every amount in the database, free delivery
-- carries no value at all, and every check happens here rather than in the
-- form. A code is unique whatever its case, because the index is on upper().
--
-- Errors are P0001 with 'admin_promos:<code>', the convention the admin order
-- actions use (0053), so the screen localizes by code:
--   not_signed_in, not_admin, promo_not_found, promo_not_platform,
--   promo_code_invalid, promo_code_taken, promo_applies_invalid,
--   promo_type_invalid, promo_value_invalid, promo_max_discount_invalid,
--   promo_limit_invalid, promo_dates_invalid, promo_reuse_invalid,
--   promo_field_unknown, promo_expired

create or replace function admin_promos_guard() returns uuid
language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception using errcode = 'P0001', message = 'admin_promos:not_signed_in';
  end if;
  if not is_admin() then
    raise exception using errcode = 'P0001', message = 'admin_promos:not_admin';
  end if;
  return v_uid;
end;
$$;

-- One promo's fields, checked together. Internal: only the writes below call
-- it, after the guard, so create and update cannot drift apart.
create or replace function admin_promo_check(
  p_code text,
  p_applies_to text,
  p_discount_type text,
  p_value numeric,
  p_max_discount bigint,
  p_total_limit int,
  p_starts_at timestamptz,
  p_expires_at timestamptz,
  p_reuse_mode text
) returns void
language plpgsql immutable set search_path = public, pg_temp as $$
begin
  if p_code is null or p_code !~ '^[A-Za-z0-9_-]{3,32}$' then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_code_invalid';
  end if;
  if p_applies_to is null or p_applies_to not in ('products', 'delivery_fee', 'both') then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_applies_invalid';
  end if;
  if p_discount_type is null or p_discount_type not in ('percent', 'fixed', 'free_delivery') then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_type_invalid';
  end if;
  if p_discount_type = 'free_delivery' then
    if p_value is not null then
      raise exception using errcode = 'P0001', message = 'admin_promos:promo_value_invalid';
    end if;
  elsif p_discount_type = 'percent' then
    if p_value is null or p_value <= 0 or p_value > 100 then
      raise exception using errcode = 'P0001', message = 'admin_promos:promo_value_invalid';
    end if;
  else
    -- a fixed discount is money: whole piasters
    if p_value is null or p_value <= 0 or p_value <> trunc(p_value) then
      raise exception using errcode = 'P0001', message = 'admin_promos:promo_value_invalid';
    end if;
  end if;
  if p_max_discount is not null and p_max_discount <= 0 then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_max_discount_invalid';
  end if;
  if p_total_limit is not null and p_total_limit <= 0 then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_limit_invalid';
  end if;
  if p_starts_at is null or p_expires_at is null or p_expires_at <= p_starts_at then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_dates_invalid';
  end if;
  if p_reuse_mode is null or p_reuse_mode not in ('single_use', 'reusable_until_expiry') then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_reuse_invalid';
  end if;
end;
$$;

create or replace function admin_create_promo(
  p_code text,
  p_applies_to text,
  p_discount_type text,
  p_expires_at timestamptz,
  p_value numeric default null,
  p_max_discount bigint default null,
  p_total_limit int default null,
  p_starts_at timestamptz default null,
  p_reuse_mode text default 'single_use'
) returns uuid
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_promos_guard();
  v_code text := btrim(coalesce(p_code, ''));
  v_starts timestamptz := coalesce(p_starts_at, now());
  v_id uuid;
begin
  perform admin_promo_check(v_code, p_applies_to, p_discount_type, p_value,
                            p_max_discount, p_total_limit, v_starts,
                            p_expires_at, p_reuse_mode);
  if exists (select 1 from promos where upper(code) = upper(v_code)) then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_code_taken';
  end if;

  begin
    insert into promos (code, source, vendor_id, applies_to, discount_type, value,
                        max_discount, total_limit, starts_at, expires_at,
                        reuse_mode, status, approved_by, funded_by)
    values (v_code, 'platform', null, p_applies_to, p_discount_type, p_value,
            p_max_discount, p_total_limit, v_starts, p_expires_at,
            p_reuse_mode, 'active', v_uid, 'platform')
    returning id into v_id;
  exception when unique_violation then
    -- two admins saving the same code at once: the index has the last word
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_code_taken';
  end;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_create_promo', 'promos', v_id::text,
          jsonb_build_object('code', v_code, 'applies_to', p_applies_to,
                             'discount_type', p_discount_type, 'value', p_value,
                             'expires_at', p_expires_at));
  return v_id;
end;
$$;

-- A patch keeps what it does not mention; a key sent as null clears an
-- optional field (the cap, the use limit, the value of a free delivery code).
create or replace function admin_update_promo(p_promo_id uuid, p_patch jsonb)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_promos_guard();
  v_patch jsonb := coalesce(p_patch, '{}'::jsonb);
  v_promo promos%rowtype;
  v_code text;
  v_applies text;
  v_type text;
  v_value numeric;
  v_max bigint;
  v_limit int;
  v_starts timestamptz;
  v_expires timestamptz;
  v_reuse text;
begin
  select * into v_promo from promos where id = p_promo_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_not_found';
  end if;
  if v_promo.source <> 'platform' then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_not_platform';
  end if;
  if exists (select 1 from jsonb_object_keys(v_patch) k
              where k not in ('code', 'applies_to', 'discount_type', 'value',
                              'max_discount', 'total_limit', 'starts_at',
                              'expires_at', 'reuse_mode')) then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_field_unknown';
  end if;

  v_code := case when v_patch ? 'code'
                 then btrim(coalesce(v_patch ->> 'code', '')) else v_promo.code end;
  v_applies := case when v_patch ? 'applies_to'
                    then v_patch ->> 'applies_to' else v_promo.applies_to end;
  v_type := case when v_patch ? 'discount_type'
                 then v_patch ->> 'discount_type' else v_promo.discount_type end;
  v_reuse := case when v_patch ? 'reuse_mode'
                  then v_patch ->> 'reuse_mode' else v_promo.reuse_mode end;

  begin
    v_value := case when v_patch ? 'value'
                    then (v_patch ->> 'value')::numeric else v_promo.value end;
    v_max := case when v_patch ? 'max_discount'
                  then (v_patch ->> 'max_discount')::bigint else v_promo.max_discount end;
    v_limit := case when v_patch ? 'total_limit'
                    then (v_patch ->> 'total_limit')::int else v_promo.total_limit end;
  exception when invalid_text_representation or numeric_value_out_of_range then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_value_invalid';
  end;

  begin
    v_starts := case when v_patch ? 'starts_at'
                     then (v_patch ->> 'starts_at')::timestamptz else v_promo.starts_at end;
    v_expires := case when v_patch ? 'expires_at'
                      then (v_patch ->> 'expires_at')::timestamptz else v_promo.expires_at end;
  exception when invalid_text_representation or datetime_field_overflow then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_dates_invalid';
  end;

  perform admin_promo_check(v_code, v_applies, v_type, v_value, v_max, v_limit,
                            v_starts, v_expires, v_reuse);
  if upper(v_code) <> upper(v_promo.code)
     and exists (select 1 from promos where upper(code) = upper(v_code)) then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_code_taken';
  end if;

  begin
    update promos
       set code = v_code, applies_to = v_applies, discount_type = v_type,
           value = v_value, max_discount = v_max, total_limit = v_limit,
           starts_at = v_starts, expires_at = v_expires, reuse_mode = v_reuse
     where id = p_promo_id;
  exception when unique_violation then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_code_taken';
  end;

  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_update_promo', 'promos', p_promo_id::text, v_patch);
end;
$$;

-- The switch: on goes back to active, off goes back to draft. A code whose
-- period has passed cannot be switched on, because nothing would honour it.
create or replace function admin_set_promo_active(p_promo_id uuid, p_active boolean)
returns void
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_uid uuid := admin_promos_guard();
  v_promo promos%rowtype;
  v_status text;
begin
  select * into v_promo from promos where id = p_promo_id for update;
  if not found then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_not_found';
  end if;
  if v_promo.source <> 'platform' then
    raise exception using errcode = 'P0001', message = 'admin_promos:promo_not_platform';
  end if;

  if p_active then
    if now() >= v_promo.expires_at then
      raise exception using errcode = 'P0001', message = 'admin_promos:promo_expired';
    end if;
    v_status := 'active';
  else
    v_status := 'draft';
  end if;
  if v_promo.status = v_status then
    return; -- already where the switch wants it
  end if;

  update promos set status = v_status where id = p_promo_id;
  insert into audit_log (actor_id, action, table_name, row_id, diff)
  values (v_uid, 'admin_set_promo_active', 'promos', p_promo_id::text,
          jsonb_build_object('active', p_active, 'from', v_promo.status));
end;
$$;

-- The screen's read: every platform promo with where it stands and what it
-- has cost so far. 'state' is what the row shows: a switched-off code is off,
-- an active one is live, scheduled or ended by its dates.
create or replace function admin_promos_list() returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  perform admin_promos_guard();
  return coalesce((
    select jsonb_agg(jsonb_build_object(
             'id', p.id,
             'code', p.code,
             'appliesTo', p.applies_to,
             'discountType', p.discount_type,
             'value', p.value,
             'maxDiscount', p.max_discount,
             'totalLimit', p.total_limit,
             'startsAt', p.starts_at,
             'expiresAt', p.expires_at,
             'reuseMode', p.reuse_mode,
             'status', p.status,
             'state', case
                        when p.status <> 'active' then 'off'
                        when now() < p.starts_at then 'scheduled'
                        when now() >= p.expires_at then 'ended'
                        else 'live' end,
             'uses', coalesce(u.uses, 0),
             'discountGiven', coalesce(u.amount, 0),
             'createdAt', p.created_at)
           order by p.created_at desc, p.id)
      from promos p
      left join (select promo_id, count(*) as uses, sum(amount) as amount
                   from promo_uses group by promo_id) u on u.promo_id = p.id
     where p.source = 'platform'), '[]'::jsonb);
end;
$$;

revoke all on function admin_promos_guard() from public, anon, authenticated;
revoke all on function admin_promo_check(text, text, text, numeric, bigint, int,
                                         timestamptz, timestamptz, text)
  from public, anon, authenticated;

revoke execute on function admin_create_promo(text, text, text, timestamptz, numeric,
                                              bigint, int, timestamptz, text)
  from public, anon;
grant execute on function admin_create_promo(text, text, text, timestamptz, numeric,
                                             bigint, int, timestamptz, text)
  to authenticated;

revoke execute on function admin_update_promo(uuid, jsonb) from public, anon;
grant execute on function admin_update_promo(uuid, jsonb) to authenticated;

revoke execute on function admin_set_promo_active(uuid, boolean) from public, anon;
grant execute on function admin_set_promo_active(uuid, boolean) to authenticated;

revoke execute on function admin_promos_list() from public, anon;
grant execute on function admin_promos_list() to authenticated;
