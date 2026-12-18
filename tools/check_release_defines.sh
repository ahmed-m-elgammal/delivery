#!/usr/bin/env bash
# Every lane that compiles a release build has to pass the dart-defines the app
# reads from the environment, or the release quietly ships the fallback branch.
# That is how MENU_PHOTO_BASE_URL went missing from all five lanes at once and
# every item photo in a release build became the placeholder: nothing failed,
# the app just drew a shop tile where a photo belonged.
#
# Each lane also refuses to build when the value does not resolve
# (docs/mobile-release.md), which catches the other half: a lane that passes the
# flag but resolves it to nothing. This check catches a lane that was edited to
# drop the flag, at pull request time, instead of on the day someone runs a
# release.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# The lanes that build something a phone runs as a release.
LANES=(
  .github/workflows/android-apk.yml
  .github/workflows/android-aab.yml
  .github/workflows/shorebird-release-android.yml
  .github/workflows/shorebird-release-ios.yml
  .github/workflows/shorebird-patch.yml
)

# The values the app reads with String.fromEnvironment and cannot invent.
DEFINES=(
  MENU_PHOTO_BASE_URL
  MAP_TILES_URL
  SUPABASE_URL
  SUPABASE_PUBLISHABLE_KEY
)

# Switches that must be OFF in every lane that ships, and only ever turned on by
# a lane that says so on purpose. Checked for the value, not just for presence:
# the address autofill's switch used to be a URL that three lanes passed and two
# did not, so the same code shipped on in the Play build and off in a Shorebird
# Android patch with nothing failing either way. A flag that decides whether a
# customer's address fills itself cannot depend on which lane compiled it.
OFF_DEFINES=(
  ADDRESS_AUTOFILL
)

failed=0
for lane in "${LANES[@]}"; do
  if [ ! -f "$lane" ]; then
    echo "::error file=$lane::lane is missing; update tools/check_release_defines.sh if it was renamed or removed"
    failed=1
    continue
  fi
  for define in "${DEFINES[@]}"; do
    if ! grep -q -- "--dart-define=${define}=" "$lane"; then
      echo "::error file=$lane::does not pass --dart-define=${define}= to the build"
      failed=1
    fi
  done
  for define in "${OFF_DEFINES[@]}"; do
    if ! grep -q -- "--dart-define=${define}=false" "$lane"; then
      echo "::error file=$lane::does not pass --dart-define=${define}=false; it must be off in every lane that ships"
      failed=1
    fi
  done
done

if [ "$failed" -ne 0 ]; then
  echo "A release lane that omits one of these compiles the empty fallback into the app."
  exit 1
fi
echo "every release lane passes ${DEFINES[*]}, and ${OFF_DEFINES[*]} is off in all of them"
