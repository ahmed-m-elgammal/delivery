# marketak-map-tiles

Serves the map: one PMTiles file (OpenStreetMap data, Protomaps build) kept in
the R2 bucket `marketak-map-tiles`, read with HTTP range requests.

- `GET /tiles/<name>-<YYYYMMDD>.pmtiles` with `Range`: one R2 read, 206 answers, CORS, `If-None-Match` gets 304. A name with a day is immutable (1 year cache); a new map is a new day and a new name, never an overwrite.
- `GET /assets/fonts/<font>/<range>.pbf` and `/assets/sprites/v4/light*.json|png`: the map fonts and sprites, from the same bucket (1 day cache). Nothing else is served, no listing.
- Edge cache on every range slice (Cache API, keyed on URL and range). A storage error answers 502 and anything unexpected 503, both with CORS headers and `no-store`.
- No secret, no writes. The file is public map data.
- The workflow `.github/workflows/map-tiles.yml` creates the bucket, cuts and uploads the pinned-day file and the fonts and sprites, deploys, and proves range, cache, 304, 404 and assets.
- Clients: set `NEXT_PUBLIC_MAP_TILES_URL` (dashboards) to `https://<worker>.workers.dev/tiles/arish-20261203.pmtiles`, and `NEXT_PUBLIC_MAP_ASSETS_URL` to `https://<worker>.workers.dev/assets` (repo variables MAP_TILES_URL and MAP_ASSETS_URL feed both in the web deploy). The app takes the same URL as the `MAP_TILES_URL` dart-define.
- Cost: R2 free tier (10 GB, free reads up to 10 million a month); Workers free tier 100 000 requests a day. Check Cloudflare's pages before launch, limits change.
- Local file for development: `tools/map/extract.sh`.

<!-- scratch: one inert line, used to observe the workers-deploy reach skip path. Do not merge. -->
