# reverse-geocode

Names the street at a point, for the address form's "use my location".

    GET /functions/v1/reverse-geocode?lat=31.1316&lon=33.8033&lang=ar
    -> {"road":"شارع الساحه","houseNumber":null,"area":"الساحة","city":"Arish"}

Every field may be null. Null `road` means there is no street to name there, which is the ordinary
answer in Arish: the town's OpenStreetMap extract has 1,195 ways and ten of them are named, and no
building in it carries a house number. The app treats that as "nothing to fill" and leaves the line
to the customer, which is what it does today.

## Why a proxy

The app never calls a geocoding provider itself:

- the provider becomes a URL and a mapper in `index.ts`, so replacing Nominatim with a paid provider
  is a deploy and not an app release;
- no provider key can end up in a build;
- the request carries the identifying `User-Agent` OpenStreetMap's usage policy requires, which an
  app cannot set reliably.

`index.ts` maps the provider's answer to four provider-neutral fields, and the app decides what a
line is (`GeocodedPlace.line` in `packages/location/lib/src/domain/reverse_geocoder.dart`). That
split is what keeps "a city is not a street" tested in Dart rather than trusted to a string built on
the server.

## Policy

Nominatim's usage policy: at most one request per second, an identifying User-Agent, and results
must be cached on our side. The cache in `index.ts` is per instance and holds up to 5,000 points at
about 10 m of precision; it keeps a screen full of taps from becoming a burst, and it is not shared
between instances. If the volume ever justifies it, a shared cache belongs in front.

Attribution: the address form shows OpenStreetMap's credit wherever the map does (`MapCredit`), and
a geocoded line is stored in the customer's own address record, which the ODbL allows. Two of the
paid alternatives forbid that without paying for permanent storage; see the pricing note in the
lane's report.

## Not deployed by this patch

`supabase functions deploy reverse-geocode` from the lane that holds the project.

It does need one secret on the project: `GEOCODE_URL`, the address of the geocode worker
(`https://marketak-geocode.<subdomain>.workers.dev`). With it unset the function answers 503
`geocoder_not_configured` to every request, which the deploy smoke now treats as a failure rather
than as four recorded codes.

If the worker has a `SHARED_SECRET`, the function needs the same value as `GEOCODE_KEY` and sends it
as `x-geocode-key`. The worker answers anyone who knows its address while that secret is unset,
which the worker's own deploy run says in a warning.
