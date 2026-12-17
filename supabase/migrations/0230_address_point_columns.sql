-- The customer's own point, readable by the app.
--
-- The vendor map shows how far each shop is from the customer, and the app
-- cannot measure that without a coordinate. addresses.location holds it as a
-- geography, which PostgREST hands back as WKB - unusable in Dart without a
-- parser. Two generated columns make the point readable in the row the address
-- list already selects: no second query, no new RPC, and no way for the
-- coordinate to drift from the point it comes from.
--
-- Nullable and absent means absent: 0175 lets an address exist with no point,
-- and both columns are then null. The app reads null as "no distance", never as
-- zero - zero is a real coordinate in the Gulf of Guinea.
--
-- geography to geometry is an immutable cast in PostGIS, so these can be
-- generated columns rather than triggers.

alter table addresses
  add column lat double precision
    generated always as (st_y(location::geometry)) stored,
  add column lon double precision
    generated always as (st_x(location::geometry)) stored;

comment on column addresses.lat is
  'The address point''s latitude, generated from location so the app can read it without WKB. Null when the address has no point (0175).';
comment on column addresses.lon is
  'The address point''s longitude, generated from location so the app can read it without WKB. Null when the address has no point (0175).';
