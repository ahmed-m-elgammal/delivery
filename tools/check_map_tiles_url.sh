#!/usr/bin/env bash
# A build bakes MAP_TILES_URL into the app, so a value that is the right shape
# but points at a dead host, the wrong object or an error page costs a whole
# build, an upload and a wait before anyone finds out - and on the phone it
# looks like a blank map, not like a bad address.
#
# This asks the address the build is about to carry for its first bytes, the way
# the picker does: one ranged GET. The pmtiles reader needs 206 with a
# content-range, and the file has to start with the PMTiles magic and a version
# byte. Anything else fails the build.
#
# A local or example host is skipped, not failed: a contributor building against
# a scratch archive should not be blocked by the network.
set -uo pipefail
url="${1:?usage: tools/check_map_tiles_url.sh <tiles url>}"

case "$url" in
  *localhost*|*127.0.0.1*|*example.com*|*example.test*|*.test/*)
    echo "map tiles: $url is a local or example host, not fetched"
    exit 0
    ;;
esac

headers=$(mktemp)
body=$(mktemp)
trap 'rm -f "$headers" "$body"' EXIT

code=$(curl -sS --max-time 25 -D "$headers" -o "$body" -w '%{http_code}' \
  -H 'Range: bytes=0-15' "$url" || echo '000')

if [ "$code" != "206" ]; then
  echo "::error::MAP_TILES_URL answered $code, not 206, to a ranged GET. The picker reads the archive with HTTP range requests, so this address cannot draw a map. Value: $url"
  head -c 200 "$body" 2>/dev/null; echo
  exit 1
fi

range=$(tr -d '\r' < "$headers" | awk 'tolower($1)=="content-range:"{print $2" "$3; exit}')
magic=$(head -c 8 "$body" | od -An -tx1 | tr -d ' \n')
if [ "$magic" != "504d54696c657303" ]; then
  echo "::error::MAP_TILES_URL answered 206 but the bytes are not a PMTiles archive (first 8 bytes: $magic, expected the PMTiles magic 504d54696c657303). The app would draw no map from it. Value: $url"
  exit 1
fi

echo "map tiles: $url serves the archive (206, content-range ${range:-unknown}, PMTiles magic present)"
