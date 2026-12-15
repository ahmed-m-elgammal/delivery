#!/usr/bin/env bash
# The menu photo address is a compile-time value: a plain `flutter test` runs
# with none, so it only ever executes the "no photo service" branch. This runs
# the same tests again with one set, so the branch a release build takes is
# executed too instead of only reasoned about.
#
# A fixed example address on purpose: the test asserts the shape of what the app
# builds from it, not that the real gateway answers. The real address is proved
# by the lane that compiles it (android-aab.yml reads it back out of the bundle)
# and by tools/prove_menu_photos.mjs against the deployed worker.
set -euo pipefail
cd "$(dirname "$0")/../packages/catalog"
flutter test \
  test/menu_photo_test.dart \
  test/menu_photo_row_test.dart \
  test/vendor_branding_test.dart \
  test/vendor_branding_row_test.dart \
  --dart-define=MENU_PHOTO_BASE_URL=https://photos.example.test
