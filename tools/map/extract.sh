#!/usr/bin/env bash
# Cuts a region out of the public Protomaps OpenStreetMap build into one PMTiles
# file. Only the needed byte ranges are downloaded (a few MB for Arish).
#
#   tools/map/extract.sh [name] [west,south,east,north] [maxzoom]
#
# Defaults: region "region", the Arish area, zoom 15. Egypt is
# 24.6,21.7,36.9,31.7. Output: web/public/map/<name>.pmtiles, which git ignores.
# Needs the pmtiles CLI: https://github.com/protomaps/go-pmtiles/releases
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
NAME="${1:-region}"
BBOX="${2:-33.5,30.8,34.5,31.4}"
MAXZOOM="${3:-15}"
# The build is daily and the newest day can still be uploading: take the
# newest one that exists.
for back in 1 2 3 4 5; do
  DAY="$(date -u -d "-$back day" +%Y%m%d)"
  if curl -fsI "https://build.protomaps.com/$DAY.pmtiles" >/dev/null; then break; fi
  DAY=""
done
[ -n "$DAY" ] || { echo "no Protomaps build found in the last 5 days" >&2; exit 1; }
mkdir -p "$ROOT/web/public/map"
pmtiles extract "https://build.protomaps.com/$DAY.pmtiles" \
  "$ROOT/web/public/map/$NAME.pmtiles" --bbox="$BBOX" --maxzoom="$MAXZOOM"
ls -l "$ROOT/web/public/map/$NAME.pmtiles"
echo "build $DAY, bbox $BBOX, maxzoom $MAXZOOM"
