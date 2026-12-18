# reverse-geocode

Names the street at a point, for the address form's "use my location".

    POST /functions/v1/reverse-geocode   {"lat":31.1316,"lon":33.8033}
    -> {"road":"شارع الساحه","houseNumber":null,"area":"الساحة","city":"Arish"}

POST with a JSON body, and only POST: the app calls this through its own Supabase client, which
sends the body and attaches the customer's token. A GET is answered 405 `method_not_allowed` rather
than quietly supported, so a client that speaks the wrong method fails at the door instead of
turning a 405 into "nothing here".

There is no language input. The worker asks every provider for the Arabic name of the street,
because the line stored on an address is the one the rider reads at the door; the app's own language
decides what the customer reads on screen, not what is stored.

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

## Timeouts

One ladder, each rung longer than the one below it: an upstream gets 1800 ms and the worker may ask
two (`workers/geocode/src/index.ts`), the worker gets 4500 ms here (`WORKER_TIMEOUT_MS`), and the
app waits 5000 ms (`AppDuration.geocodeWait`). They were 4000 / 4000 / 4000, so a two-upstream miss
was cut off by this function and again by the phone before the worker could finish, and the customer
waited four seconds for an answer that was never going to arrive.
