# marketak-map-tiles

Serves the map: one PMTiles file (OpenStreetMap data, Protomaps build) kept in
the R2 bucket `marketak-map-tiles`, read with HTTP range requests.

- `GET /tiles/<name>.pmtiles` with `Range`, 206 answers, CORS, 1 day cache. Nothing else is served.
- No secret, no writes. The file is public map data.
- The workflow `.github/workflows/map-tiles.yml` creates the bucket, cuts and uploads the file, deploys, and proves a range request.
- Clients: set `NEXT_PUBLIC_MAP_TILES_URL` (dashboards) to `https://<worker>.workers.dev/tiles/arish.pmtiles`.
- Cost: R2 free tier (10 GB, free reads up to 10 million a month); Workers free tier 100 000 requests a day. Check Cloudflare's pages before launch, limits change.
- Local file for development: `tools/map/extract.sh`.
