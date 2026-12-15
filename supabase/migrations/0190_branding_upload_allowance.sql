-- 0190: an allowance on logo and cover uploads, so the branding route cannot be
-- a free loop over one account.
--
-- /photos already reserves the day's Workers AI neurons before the model is
-- called (0117). /branding spends no neurons, but it does write objects into the
-- bucket and can be called in a loop, so it gets the same shape of gate: one
-- statement that takes the row lock, counted per UTC day, keyed on auth.uid()
-- because the account is the signed-in person and not the restaurant.
--
-- The ceiling is a setting (AGENTS.md rule 5), not a constant: ten uploads a day
-- is far more than a vendor replacing a logo and a cover needs, and low enough
-- that a loop is stopped. A refused upload does not eat the allowance: the
-- count is put back, so a vendor who hits the ceiling is not also locked out of
-- the next day's first attempt.
--
-- The table is readable as empty, writable only via the function. Row level
-- security is on with no policies at all, so a client select answers zero rows
-- and a client insert is refused; select stays granted because the API role
-- grant test requires it on every table (007z), and insert, update and delete
-- stay revoked so nothing but the security definer function below writes a
-- count.
--
-- Errors are P0001 with 'branding_upload:<code>': not_signed_in.

insert into settings (key, value, description) values
  ('branding_uploads_per_day', '10'::jsonb, 'Logo and cover uploads one account may make per UTC day')
on conflict (key) do nothing;

-- every seeded setting needs a rule, or update_settings refuses it as an
-- unknown_setting and the admin screen cannot edit it (0049, and the suite's
-- 042_admin_settings). Bounds approved by Ali through main, 15 Dec 2026.
insert into setting_rules (key, kind, min_value, max_value, options, nullable) values
  ('branding_uploads_per_day', 'int', 1, 100, null, false)
on conflict (key) do nothing;

create table if not exists branding_uploads (
  account uuid not null,
  day date not null,
  uploads int not null default 0,
  primary key (account, day)
);
alter table branding_uploads enable row level security;
revoke all on table branding_uploads from public, anon, authenticated;
-- readable as empty, never writable: no policy means no row is visible and no
-- row can be written, whatever the grant says
grant select on table branding_uploads to anon, authenticated, service_role;

create or replace function branding_reserve_upload() returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_account uuid := (select auth.uid());
  v_day date := (now() at time zone 'utc')::date;
  v_ceiling int;
  v_used int;
begin
  if v_account is null then
    raise exception 'branding_upload:not_signed_in' using errcode = 'P0001';
  end if;

  select coalesce((value #>> '{}')::int, 10) into v_ceiling
    from settings where key = 'branding_uploads_per_day';
  v_ceiling := coalesce(v_ceiling, 10);

  insert into branding_uploads (account, day, uploads) values (v_account, v_day, 1)
  on conflict (account, day) do update set uploads = branding_uploads.uploads + 1
  returning uploads into v_used;

  if v_used > v_ceiling then
    update branding_uploads set uploads = uploads - 1
     where account = v_account and day = v_day;
    return jsonb_build_object('allowed', false, 'used', v_ceiling, 'ceiling', v_ceiling);
  end if;
  return jsonb_build_object('allowed', true, 'used', v_used, 'ceiling', v_ceiling);
end $$;

revoke execute on function branding_reserve_upload() from public, anon;
grant execute on function branding_reserve_upload() to authenticated;
