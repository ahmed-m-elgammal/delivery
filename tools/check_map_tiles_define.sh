#!/usr/bin/env bash
# MAP_TILES_URL is a dart-define, so a lane that drops the flag - or a lane that
# passes it while the repository variable behind it is empty - compiles the app's
# "no map" branch. Nothing fails: the address picker opens, the customer has no
# map to drop a pin on, and the build looks fine from every side. That is the
# hole MENU_PHOTO_BASE_URL had before its guard, one variable short.
#
# This is the static half, run at pull request time: every lane that ships
# something a phone runs must pass the define AND carry the step that refuses to
# build when it resolves to nothing. The runtime half is that step.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

LANES=(
  .github/workflows/android-apk.yml
  .github/workflows/android-aab.yml
  .github/workflows/shorebird-release-android.yml
  .github/workflows/shorebird-release-ios.yml
  .github/workflows/shorebird-patch.yml
)

failed=0
for lane in "${LANES[@]}"; do
  if [ ! -f "$lane" ]; then
    echo "::error file=$lane::lane is missing; update tools/check_map_tiles_define.sh if it was renamed or removed"
    failed=1
    continue
  fi
  if ! grep -q -- '--dart-define=MAP_TILES_URL=' "$lane"; then
    echo "::error file=$lane::does not pass --dart-define=MAP_TILES_URL= to the build, so this lane ships a build with no map"
    failed=1
  fi
  if ! grep -q 'refuse to build when the map would draw nothing' "$lane"; then
    echo "::error file=$lane::has no step refusing to build when MAP_TILES_URL resolves to nothing, so an empty variable ships a build with no map and nothing goes red"
    failed=1
  fi
done

if [ "$failed" -ne 0 ]; then
  echo "A lane that ships a build has to prove the map has a source; the address picker has no map without one."
  exit 1
fi
echo "every shipping lane passes MAP_TILES_URL and refuses to build without it"
