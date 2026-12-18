-- 0237: the four real shops stand in Al Arish, not at the Cairo seed.
--
-- Every branch of the four production vendors was written by
-- supabase/seed/production-vendor-seed.sql (2. branches), which copied them
-- from the test project: four Cairo addresses, one of them a real mall, and
-- four Cairo points. Ali confirmed on 18 Dec 2026 that the shops are in Al
-- Arish and that the Cairo pairs were test data, and the same day sent each
-- shop's own Google Maps link. The points below are what those four links
-- resolve to, read on 18 Dec 2026:
--
--   Rokna Cafe      maps.app.goo.gl/A8JKNd9MpxB41Fbz6
--                   -> Rokna Restaurant and Cafe, Third Al Areesh
--   Crepe Corner    maps.app.goo.gl/tGktw9tZHpe6jhum6
--                   -> Crepe Corner, Qesm Thaleth Al Arish
--   Pizza Corner    maps.app.goo.gl/TbgjTVbmj8dki1DB8
--                   -> Pizza Roma | العريش, Third Al Areesh (the listing Ali's
--                      link opens; the shop is Pizza Corner in our catalogue)
--   T.E.B.Y         maps.app.goo.gl/pt2FtGP4ngpfKCW66
--                   -> مطعم ترويقة, Shokry Al Kotaly St, Third Al Areesh
--
-- The address lines are Google's own for the same points, minus the plus code
-- and postal code, which no customer reads. The Arabic line carries the
-- district and governorate only: Google has no Arabic name for either street,
-- and inventing one would put a wrong name on a shop page.
--
-- Keyed by slug rather than by branch id: the same four shops exist in both
-- projects (the seed copied them from test), and a branch id is only right in
-- one of them. Only the first branch by (created_at, id) moves, which is the
-- branch the shop page shows and place_order picks (0035, 0046), so a vendor
-- that later grows a second branch does not get this pin copied onto it.
--
-- Inside the map. The archive the app draws is one PMTiles file and it states
-- its own box in its header: 33.5-34.5 E, 30.8-31.4 N
-- (web/public/map/region.pmtiles, read on 18 Dec 2026). All four points are
-- inside it, so a customer's map can draw them. The app's northSinai constant
-- (32.20-34.93 E, 29.90-31.52 N) is wider than the archive and would have said
-- yes to a point with no tiles under it; these four are inside both.
--
-- Not touched here: the branch name (it shows only when a vendor has more than
-- one branch, and each has one), prices, menus, photos, and the coverage
-- behaviour itself, which 0235 and the map lane own.

with pin(slug, lat, lon, address, address_ar) as (values
  ('rokna-cafe',   31.1219107, 33.7188376,
   'Third Al Arish, North Sinai, Egypt',
   'ثالث العريش، شمال سيناء، مصر'),
  ('crepe-corner', 31.1217357, 33.7179869,
   'El-Forn, Third Al Arish, North Sinai, Egypt',
   'ثالث العريش، شمال سيناء، مصر'),
  ('pizza-corner', 31.1213791, 33.7183281,
   'El-Forn, Third Al Arish, North Sinai, Egypt',
   'ثالث العريش، شمال سيناء، مصر'),
  ('teby',         31.1214033, 33.7214086,
   'Shokry Al Kotaly St, Third Al Arish, North Sinai, Egypt',
   'ثالث العريش، شمال سيناء، مصر')
),
target as (
  select v.slug, b.id
    from public.vendors v
    join lateral (
      select b2.id
        from public.vendor_branches b2
       where b2.vendor_id = v.id
       order by b2.created_at, b2.id
       limit 1
    ) b on true
   where v.slug in (select slug from pin)
)
update public.vendor_branches vb
   set location = st_setsrid(st_makepoint(p.lon, p.lat), 4326)::geography,
       address = p.address,
       address_i18n = jsonb_build_object('en', p.address, 'ar', p.address_ar)
  from target t
  join pin p on p.slug = t.slug
 where vb.id = t.id;

-- Undo, one statement: put the seed rows back (address and the Cairo point as
-- the seed wrote it, WKB hex and all). Keyed by slug for the same reason the
-- write is, so it works in either project.
--
-- with seed(slug, address, address_ar, wkb) as (values
--   ('rokna-cafe',   '87 Sharia El-Duwaidar, King Park Mall, Hada''iq El Qobbah, Cairo', null::text,
--    '0101000020E6100000C553347B45483F404C906C0954143E40'),
--   ('pizza-corner', 'Heliopolis, Cairo (seed location, not a verified storefront)', null,
--    '0101000020E61000008195438B6C173E404F401361C3533F40'),
--   ('crepe-corner', 'Maadi, Cairo (seed location, not a verified storefront)', null,
--    '0101000020E6100000F6285C8FC2F53D40C3F5285C8F423F40'),
--   ('teby',         'Nasr City, Cairo (seed location, not a verified storefront)',
--    'Nasr City, Cairo (seed location, not a verified storefront)',
--    '0101000020E610000075931804560E3E40D7A3703D0A573F40')
-- ), target as (
--   select v.slug, b.id from public.vendors v
--     join lateral (select b2.id from public.vendor_branches b2
--                    where b2.vendor_id = v.id order by b2.created_at, b2.id limit 1) b on true
--    where v.slug in (select slug from seed)
-- )
-- update public.vendor_branches vb
--    set location = ST_GeogFromWKB(decode(s.wkb, 'hex')),
--        address = s.address,
--        address_i18n = case when s.address_ar is null then null
--                            else jsonb_build_object('en', s.address, 'ar', s.address_ar) end
--   from target t join seed s on s.slug = t.slug
--  where vb.id = t.id;
