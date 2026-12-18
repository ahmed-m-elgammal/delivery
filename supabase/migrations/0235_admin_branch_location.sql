-- 0235: an admin sets a branch's map point from the dashboard.
--
-- Until now no screen could set vendor_branches.location. 0051 lets a vendor
-- write its own branch name, address, phones and preparation time and nothing
-- else, admin_create_vendor creates a branch with no point at all, and the
-- dashboard's branch screen has no map. A branch point therefore changed only
-- by SQL, and every shop added from a screen arrived pin-less.
--
-- Two functions, admin only in the same way as 0055: anyone else gets 42501.
--
--   admin_vendor_branches(p_vendor_id)  what the screen reads: one object per
--     branch with its point read out as lat and lon, because a map needs two
--     numbers and geography is not one.
--   admin_set_branch_location(p_branch_id, p_lat, p_lon)  the write. Both null
--     clears the point, which is a real state: a branch whose point nobody has
--     confirmed yet.
--
-- Why a function and not an update policy: vendor_branches has no update
-- policy (0017), so a client update changes nothing, and a policy limits rows,
-- not columns. One security definer function owns the write, checks the caller
-- with is_admin, and checks every value before it writes, exactly as 0051 does
-- for the vendor's own fields.
--
-- What this function can and cannot tell. The column is geography(lon, lat) as
-- 0003 declares, so a pair stored the wrong way round is still a valid point
-- and this function cannot know it is in the sea: telling Heliopolis from a
-- point off Abu Qir is a judgement about the shop, and the admin making the
-- pick is the one who can make it. What it does refuse is anything that is not
-- a point at all: a latitude outside -90..90, a longitude outside -180..180,
-- NaN and the infinities (PostgreSQL sorts NaN above every number, so the upper
-- bound catches it), and (0, 0), which is what a device reports before it has a
-- fix.
--
-- Errors are P0001 with the message 'branch_location:<code>' so the dashboard
-- maps the code to a localized line and never shows server text:
--   branch_not_found, invalid_point
-- A caller who is not an admin gets 42501, the same code the other admin writes
-- answer with.

create or replace function admin_vendor_branches(p_vendor_id uuid)
returns jsonb
language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;
  if not exists (select 1 from vendors where id = p_vendor_id) then
    raise exception 'branch_location:branch_not_found' using errcode = 'P0001';
  end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object(
      'id', b.id,
      'name', b.name,
      'address', b.address,
      -- geography is lon/lat, so x is the longitude and y the latitude (0228)
      'lat', case when b.location is null then null else st_y(b.location::geometry) end,
      'lon', case when b.location is null then null else st_x(b.location::geometry) end,
      'is_active', b.is_active,
      'prep_time_min', b.prep_time_min) order by b.created_at, b.id)
    from vendor_branches b where b.vendor_id = p_vendor_id), '[]'::jsonb);
end $$;

create or replace function admin_set_branch_location(
  p_branch_id uuid,
  p_lat double precision default null,
  p_lon double precision default null
) returns jsonb
language plpgsql volatile security definer set search_path = public, pg_temp as $$
declare
  v_lat double precision;
  v_lon double precision;
begin
  if not is_admin() then
    raise exception 'admin only' using errcode = '42501';
  end if;

  -- lock the row so a save and a clear of the same branch run one after the
  -- other instead of one writing over what the other just set
  perform 1 from vendor_branches where id = p_branch_id for update;
  if not found then
    raise exception 'branch_location:branch_not_found' using errcode = 'P0001';
  end if;

  -- both or neither: half a point is a client bug, not a place
  if (p_lat is null) <> (p_lon is null) then
    raise exception 'branch_location:invalid_point' using errcode = 'P0001';
  end if;

  if p_lat is not null then
    if p_lat < -90 or p_lat > 90 or p_lon < -180 or p_lon > 180 then
      raise exception 'branch_location:invalid_point' using errcode = 'P0001';
    end if;
    if p_lat = 0 and p_lon = 0 then
      raise exception 'branch_location:invalid_point' using errcode = 'P0001';
    end if;
  end if;

  update vendor_branches
     set location = case when p_lat is null then null
                         else st_setsrid(st_makepoint(p_lon, p_lat), 4326)::geography end
   where id = p_branch_id
   returning case when location is null then null else st_y(location::geometry) end,
             case when location is null then null else st_x(location::geometry) end
    into v_lat, v_lon;

  return jsonb_build_object('id', p_branch_id, 'lat', v_lat, 'lon', v_lon);
end $$;

revoke execute on function admin_vendor_branches(uuid) from public, anon;
revoke execute on function admin_set_branch_location(uuid, double precision, double precision) from public, anon;
grant execute on function admin_vendor_branches(uuid) to authenticated;
grant execute on function admin_set_branch_location(uuid, double precision, double precision) to authenticated;
