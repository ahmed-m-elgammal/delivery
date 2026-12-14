# Mobile release: SDK targets, size, and what the stores require

Checked 5 December 2026 against the sources linked below. Store rules change on
a yearly cadence, so re-read the two requirement pages before a submission
rather than trusting this file.

## What Google Play requires today

- **Target API level.** From 31 August 2026, new apps and app updates must target
  Android 16 (API level 36). An extension to 1 November 2026 can be requested in
  Play Console. Apps that stay on an older target keep working but become
  unavailable to new users on newer Android versions.
  <https://developer.android.com/google/play/requirements/target-sdk>
- **64-bit.** Apps published on Play must support 64-bit architectures. Flutter
  builds `arm64-v8a`, `armeabi-v7a` and `x86_64`, so this is met by default.
  <https://developer.android.com/google/play/requirements/64-bit>
- **App bundle, not APK.** New apps have had to be published as an Android App
  Bundle since August 2021. APKs stay useful for sideloading and for the test
  build the Android APK workflow produces.
  <https://developer.android.com/guide/app-bundle>
- **Size limits**, measured as compressed download size: base module 500 MB, each
  feature module 500 MB, each asset pack 1.5 GB, 4 GB total for everything
  installed up front, 30 GB for on-demand asset packs. Publishing APKs instead of
  bundles keeps the old 100 MB APK cap. Any app over 200 MB shows the user a
  "large download" notice on mobile data.
  <https://support.google.com/googleplay/android-developer/answer/9859372>

**Target SDK is not minimum SDK.** Play sets no minimum `minSdk` at all. The
floor comes from the stack: Flutter 3.50 supports Android 24 and later (23 and
earlier are unsupported), and the Firebase Android SDK requires API 24.
<https://docs.flutter.dev/reference/supported-platforms>
<https://firebase.google.com/docs/android/setup>

## What this app declares

`app/android/app/build.gradle.kts` takes all four values from the Flutter SDK
rather than pinning them: `compileSdk` 36, `targetSdk` 36, `minSdk` 24, NDK
28.2.13676358. Those are Flutter 3.50's defaults (see `FlutterExtension.kt` in
`packages/flutter_tools/gradle`), so the project already targets what Play asks
for and already sits on the lowest `minSdk` the stack allows. Pinning the numbers
in the Gradle file would only make them go stale the next time Play moves the
target.

## iOS

- Apple requires iOS and iPadOS apps uploaded to App Store Connect to target
  iOS 13 or later, and to be built with Xcode 26 or later against an iOS 26 SDK.
  <https://developer.apple.com/news/upcoming-requirements/>
- Flutter 3.50 supports deploying to iOS 15 through 27; 14 and earlier are
  unsupported. <https://docs.flutter.dev/reference/supported-platforms>
- This app is at `IPHONEOS_DEPLOYMENT_TARGET = 15.0`, which is Flutter's floor
  and well above Apple's. `TARGETED_DEVICE_FAMILY = "1,2"` covers iPhone and
  iPad, and `Info.plist` already carries the iPad orientation set. The iOS
  release lane pins `Xcode_26.6.app` on `macos-26`, which meets the Xcode 26
  requirement (`docs/ota-updates.md`).

So the iOS side needs no change for the current rules. What is left there is
signing and store metadata, both of which need the Apple Developer Program.

### Privacy manifest

`app/ios/Runner/PrivacyInfo.xcprivacy` is the app's own manifest, and the Runner
target's Resources phase copies it into the bundle root. It declares no
tracking, no required-reason API, and the data the app itself collects: name,
email address, phone number, physical address, precise location, purchase
history, the push token as a device ID, the text the customer types (the note on
an order line, and the floor, flat, landmark and note on an address) as other
user content, and the account id every call is made under.

Customer support is not declared, and that is a decision, not an omission: the
Help controls on an order build a `tel:` or `https://wa.me` link and hand it to
the phone's dialler or to WhatsApp (`packages/help/src/domain/support_contacts.dart`,
opened through `url_launcher`). The app sends and stores nothing, so it collects
no support data. An in-app support form would put the entry back.

- `NSPrivacyAccessedAPITypes` is empty because the app's own code calls none of
the covered APIs. `AppDelegate.swift` and `SceneDelegate.swift` touch no
  UserDefaults, file timestamp, disk space, boot time or keyboard API, and the
  Dart code's file access goes through `dart:io`, whose native side lives in
  `Flutter.framework` - a bundle that ships its own manifest (the engine's
  `shell/platform/darwin/ios/framework/PrivacyInfo.xcprivacy` declares file
  timestamps and system boot time).
- The plugins that do call these APIs ship their own manifest and bundle it:
  `shared_preferences_foundation` (user defaults, `1C8F.1`) and
  `firebase_messaging` (user defaults, `CA92.1`). Apple's rule is per bundle:
  "For each executable or dynamic library in an app that uses a required reason
  API, the bundle that includes the executable or dynamic library needs to
  include a privacy manifest file that reports the API."
- Re-check this before a release that adds a plugin or native code. Apple's list
  of covered APIs is the source of truth:
  <https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api>

## Size levers, in the order they move the number

1. **R8 code shrinking and resource shrinking.** On in every release build. The
   Flutter plugin sets both and adds `proguard-android-optimize.txt` plus its own
   `flutter_proguard_rules.pro`; `app/android/app/proguard-rules.pro` is the
   app's layer on top. AGP 9 accepts only `proguard-android-optimize.txt` as the
   default file, because `proguard-android.txt` carries `-dontoptimize`.
   <https://developer.android.com/studio/build/shrink-code>
2. **Dart obfuscation and symbol stripping.** `--obfuscate --split-debug-info`
   drops Dart symbol names from `libapp.so`. Worth roughly a tenth of the Dart
   code size; see the cost below before turning it on.
3. **Per-ABI splits.** Play generates them automatically from an `.aab`, so a
   Play release gets this for free. For a sideloaded APK, `--split-per-abi`
   gives one APK per architecture instead of one fat APK carrying all three.
4. **Icon and font tree shaking.** On by default: only the glyphs the app uses
   from `MaterialIcons` ship. Passing `--no-tree-shake-icons` turns it off, so
   don't.
5. **Shipping 64-bit only.** Dropping `armeabi-v7a` roughly halves the native
   libraries, but the app then will not install on 32-bit devices. Play allows a
   64-bit-only release; whether it suits this market is a product call.
6. **Assets.** `assets/lottie` is 12 KB, so there is nothing to win here. This
   becomes a lever only if artwork or map tiles are ever bundled.

## What obfuscation costs

With `--obfuscate`, a Dart stack trace from a crash is unreadable until it is
symbolized against the `--split-debug-info` directory from that exact build:

    flutter symbolize -i stack.txt -d build/symbols

Those symbol files have to be kept for every release that ships. Play Console's
automatic retrace covers R8's `mapping.txt`, not Dart. The R8 side is unaffected
by this flag: its rules live in `proguard-rules.pro` either way.

## Checking the numbers

    flutter build apk --analyze-size --target-platform android-arm64
    flutter build appbundle --analyze-size

Each prints a size breakdown and writes a JSON file for the DevTools app size
tool. For the download size Play will actually serve, read the App size page in
Play Console after an upload; before that, `bundletool` gives a close estimate.
<https://docs.flutter.dev/perf/app-size>

## The size budget in CI

The Android APK workflow fails a build when any split goes over 25,000,000
bytes. The number came from the largest split on 1c412d6c, x86_64 at 23,024,735
bytes, rounded up to the next 100,000 and given 8 percent for a routine Flutter
or AGP upgrade to land in. It rose from 23,000,000 because Crashlytics 6.2.0
brought its Android SDK and native crash libraries, about 1.9 MB on that split;
the earlier number was the same calculation on 82f41d5 (21,165,048 bytes).

Note which split set it: x86_64 is the emulator split, and no phone downloads
it. So the budget protects the build from bloat rather than describing what a
phone gets; arm64 and armeabi sit below it. One budget for all three is
deliberate, because three numbers fitted to today's build would be raised one at
a time until none of them meant anything.

Raising the budget is a decision with a reason. A change that needs more room
says what it added and why, in the PR that raises it.

## The menu photo service address

A vendor's item photos are served by the gateway in `workers/menu-photos`, at
`https://marketak-menu-photos.<account subdomain>.workers.dev`. The app reads it
from a build value, `MENU_PHOTO_BASE_URL`, because the address differs between
the test project and production.

Nobody pastes that address. Each lane that compiles a release resolves it the
same way the dashboard build does: the repository variable `MENU_PHOTOS_URL`
when it is set, otherwise `tools/cf_worker_url.sh marketak-menu-photos`, which
asks Cloudflare for the account's workers.dev subdomain and builds the address
from the worker's name.

    # the five lanes that pass it
    .github/workflows/android-apk.yml
    .github/workflows/android-aab.yml
    .github/workflows/shorebird-release-android.yml
    .github/workflows/shorebird-release-ios.yml   (the release and the patch step)
    .github/workflows/shorebird-patch.yml

Each of them fails the build when neither resolves, rather than passing an empty
string. That is not belt-and-braces: the empty string is a working build. The
app compiles `''`, `menuPhotoUrl()` answers null for every item, and every photo
slot draws the shop placeholder, so a release with no photo service is
indistinguishable from a menu where no vendor uploaded a photo. That is how all
five lanes shipped without it. `tools/check_release_defines.sh` runs on every
pull request and fails a lane that drops the flag, and the AAB lane reads the
address back out of the compiled bundle, so a define that does not reach the
build fails there too.

A patch must carry the release's defines. A patch built without this one does
not add photos to a release that had them: it takes them away.

Running the app against the real gateway on a phone or emulator:

    cd app
    flutter run \
      --dart-define=MENU_PHOTO_BASE_URL=https://marketak-menu-photos.<subdomain>.workers.dev

and `tools/check_menu_photo_define.sh` runs the catalog tests with the value set,
so the branch a release takes is executed in CI and not only the "no photo
service" one.
