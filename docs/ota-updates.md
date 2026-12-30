# Over-the-air updates (Shorebird code push)

How a fix reaches a phone without waiting for a store review, and what still
needs a store release. Ali asked for this (Telegram 52379812, restated 4 Dec
2026 in 57134240) and set the scope to Android **and** iOS (57136831).

Shorebird is the only OTA mechanism in this repo. It patches the Dart code of
a Flutter app; it is not a second release channel and not a way to change
native code.

## The one rule that decides everything else

**A build can only take a patch if it was built with `shorebird release`.**

`flutter build apk` / `flutter build appbundle`, and therefore
`.github/workflows/android-apk.yml`, produce a build that will never check for
or accept a patch. Those artifacts stay install-and-look only. Every build that
reaches a customer or a rider comes from
`.github/workflows/shorebird-release-android.yml` (or the iOS lane).

## What can go out as a patch

| Change | Patch | Store release |
| --- | --- | --- |
| Dart code: screens, ViewModels, business logic, formatters | yes | |
| Generated localization code (`app_localizations*.dart`, ARB strings) | yes | |
| A pure-Dart dependency (no native code) | yes | |
| Native code: Kotlin/Java, Swift/Objective-C, `android/` or `ios/` build files | | yes |
| A plugin with native code, added or upgraded | | yes |
| Assets: images, fonts, anything under `pubspec` assets, `assets/lottie/` | | yes |
| Flutter version change | | yes |
| Anything that changes the app id, permissions, or the store listing | | yes |

Shorebird checks for native and asset differences itself and blocks the patch.
`--allow-native-diffs` and `--allow-asset-diffs` are not used here: a patch
cannot carry either, so the flag would only ship a lie.

On iOS the changed Dart runs in an interpreter rather than as compiled code.
Unchanged code still runs natively. For ordinary screens and logic this is not
noticeable; image or large-data processing can be. A patch installs on a
physical iPhone only, never the simulator.

## One-time setup

### What Ali has to do or buy

1. **Shorebird account** at shorebird.dev (free to start). Then create a
   **service account** (Console -> organization Settings -> Service accounts,
   role Developer) and an **API key** on it. A service account key keeps
   working whoever set up CI, and the audit log shows the job's actions.
   Personal keys from `shorebird login:ci` stopped working on 1 Oct 2026, so
   the key has to come from the console.
2. **Google Play account**, $25 once, to upload the first `.aab`.
3. **Apple Developer Program**, $99 a year, plus an **App Store Connect API
   key** (key id, issuer id and the `.p8`), needed before the iOS lane can run.
4. **The Android upload keystore.** It has to be created once and kept: Play
   refuses a later upload signed with a different key, and a build signed with
   a throwaway key can never be patched. Back it up the way `tasks.md` 0.30
   says (Ali's vault plus one encrypted offline copy). The ephemeral keystore
   in `android-apk.yml` is not this key.

### Repository secrets

| Secret | What it is |
| --- | --- |
| `SHOREBIRD_TOKEN` | the service account API key |
| `ANDROID_KEYSTORE_BASE64` | the upload keystore, base64 (`base64 -w0 upload.jks`) |
| `ANDROID_KEYSTORE_PASSWORD` | its store password |
| `ANDROID_KEY_ALIAS` | its key alias |
| `ANDROID_KEY_PASSWORD` | its key password |
| `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` | already set; a release refuses to build without them, because that build would be a demo app |
| `IOS_CERTIFICATE_BASE64`, `IOS_CERTIFICATE_PASSWORD`, `IOS_PROVISION_PROFILE_BASE64`, `IOS_KEYCHAIN_PASSWORD` | iOS signing, only for the iOS lane |
| `IOS_PROVISION_PROFILE_EXTENSION_BASE64` | the NotificationService extension's App Store profile, base64. An app extension is its own app id (`com.jaylak.mobile.NotificationService`) and cannot be signed with the app's profile, so the lane needs this second profile as well |
| `APPSTORE_CONNECT_KEY_ID`, `APPSTORE_CONNECT_ISSUER_ID`, `APPSTORE_CONNECT_KEY_P8_BASE64` | optional: uploads the IPA to App Store Connect instead of keeping it as an artifact |

### Repository variables for the iOS lane

These are variables (Settings -> Secrets and variables -> Actions -> Variables
tab), not secrets: they are account identifiers, not credentials.

| Variable | What it is |
| --- | --- |
| `IOS_RELEASE_ENABLED` | `true` turns the iOS lane on. Set it last, once everything below exists |
| `IOS_DEVELOPMENT_TEAM` | Ali's Apple team id, 10 characters (Apple Developer account -> Membership details) |
| `IOS_PROVISIONING_PROFILE_NAME` | the App Store provisioning profile's exact name in the Apple Developer portal, for `com.jaylak.mobile` with push enabled |
| `IOS_PROVISIONING_PROFILE_NAME_EXTENSION` | the same, for `com.jaylak.mobile.NotificationService`: the extension's own App Store profile's exact name |

They are not written into the repo: the lane writes them into
`app/ios/Flutter/Signing.xcconfig`, `app/ios/Flutter/ExtensionSigning.xcconfig`
and `app/ios/ExportOptions.plist` on the runner, so no team id is committed and
nobody has to edit the Xcode project. The extension file exists because the
NotificationService target needs the same team and signing style but its own
profile: with only one profile the archive stops at "Signing for
NotificationService requires a development team", which is what happened on
28 December.
The committed copies keep `YOUR_TEAM_ID` / `YOUR_PROFILE_NAME` placeholders,
which the lane replaces and then checks.

An unset secret reaches the runner as an empty string and nothing warns about
it, so both Android workflows check the four signing secrets by name before
they build, and then run `keytool -list -alias "$ANDROID_KEY_ALIAS"` against
the decoded keystore. A missing or wrong alias stops the run in seconds with
the secret's name in the message, instead of a Gradle build failing at
`signReleaseBundle` with `No key with alias '' found in keystore`. If a run
fails that way, the missing secret is `ANDROID_KEY_ALIAS` (the alias passed to
`keytool -genkeypair`, usually `upload`), not a damaged keystore.

### Initialize the app once

`app/shorebird.yaml` is committed with a placeholder `app_id` so the app builds
and the asset is wired. Replace it once, with the CLI signed in as Ali's
account:

```
cd app
rm shorebird.yaml          # init stops if a file is already there
shorebird init --display-name Marketak
git add shorebird.yaml pubspec.yaml && git commit -m "ota: the real Shorebird app id"
```

`init` writes the real `app_id`, keeps `shorebird.yaml` in `pubspec` assets and
checks that the app is ready (INTERNET permission, no legacy
`keepDebugSymbols`). Do not run `shorebird init --force` after the first
release: it creates new apps and the builds already on phones keep asking the
old id for patches.

The release and patch workflows refuse to run while the placeholder is still
in the file.

## Running a release

The version is not typed into a workflow. `app/pubspec.yaml` holds it, as
`version: 1.0.0+4`. Everything on the name side is what users see; the number
after the `+` is the Android versionCode, the App Store build number and the
number on the profile screen. **Raise that build number by one for every
build** (now `1.0.0+4`, next `1.0.0+5`): Play and App Store Connect both
refuse a number they have already received, and the release lanes read the
pubspec, so the stores cannot drift apart.

Actions -> **Shorebird release (Android)** -> Run workflow.

- `artifact`: `aab` for Google Play, `apk` for a rehearsal on a real phone.
- `flutter_version`: pinned to `3.50.2`, the same version `ci.yml` builds
  with. Leave it alone: Android and iOS releases of the same version must use
  the same Flutter, or Shorebird refuses the second platform ("was built with
  Flutter ..., not ..."). A patch always builds with its release's version.

The workflow keeps the `.aab` (or `.apk`) and the release log as artifacts.
Upload the `.aab` to Play Console by hand for now; automating that needs a Play
service account, which is not set up.

A rehearsal on a real phone is its own release: raise the build number in
`app/pubspec.yaml`, build it as an `apk`, install it, patch it, and confirm the
patch lands. Then raise the number again and build the store release as an
`aab`.

## Running a patch

Actions -> **Shorebird patch (Android)** -> Run workflow.

- `release_version`: the version users actually have, **not** a newer release
  that is still in store review. `latest` in the CLI means the most recently
  updated release, which may be the one in review, so the workflow asks for the
  exact version instead.
- `description`: one line on what the fix is. It goes into the run summary;
  copy it into the patch's Notes in the Shorebird console if you want it kept
  there (the CLI has no notes flag).
- `track`: `staging` first.
- `dry_run`: builds and checks the patch without publishing it.

The patch carries the release's dart-defines and build flags, or it would
change values it never meant to touch.

### The rollout policy

1. Patch to the `staging` track. This app asks for the `stable` track, so a
   staging patch reaches **no** device until it is promoted; publishing to
   staging is how a patch is built and checked without serving it to anyone.
   Only a build that asks for another track (`package:shorebird_code_push`)
   would pick it up directly.
2. Promote to `stable`, then install on a real phone, open the app twice (the
   update downloads on one launch and applies on the next), and check the fix.
   With no users on the release yet, promote first and roll back after the
   check; once a release is in the store, test on a phone that reads `staging`
   and promote only after that.
   Promote from Actions -> **Shorebird patch track** -> action `promote`, or
   `shorebird patches promote --release-version 1.0.0+1 --patch-number 3`
4. If you want to go gradually, publish to `stable` with `--rollout 10`
   (percentage rollouts are on every plan; the device needs a release built
   with Flutter 3.35.7 or newer) and raise it later with
   `shorebird patches rollout --release-version 1.0.0+1 --patch-number 3 --percentage 50`.
5. A patch that makes things worse is rolled back, not deleted. Actions ->
   **Shorebird patch track** -> action `rollback` (or
   `shorebird patches rollback --release-version 1.0.0+1 --patch-number 3`),
   and `rollforward` puts it back once it is fixed. Rollback is remote: devices
   drop the patch and run the release code again on their next check, so nobody
   has to reinstall anything.

`shorebird-patch-track.yml` exists so promoting and rolling back need no
laptop and no API key: it runs `promote`, `set-track`, `rollback`,
`rollforward` or `list` against a release and patch number, and every one of
those is reversible.

A patch is never published straight to `stable` from CI without the staging
check. That is the policy this repo follows.

## The iOS lane

`.github/workflows/shorebird-release-ios.yml` is written and switched off. It
runs on a GitHub macOS runner, so no Mac of our own is needed for a release. A
release and every patch to it must use the same Xcode on the same runner image,
or Shorebird can report asset or native changes that were never made; the
workflow takes both the runner image and the Xcode path as inputs so the two can
be kept identical.

The image the lane actually gets is `macos-26-intel` (Xcode 26.6, the same
Xcode the 1.0.0 line was built with): on 30 December the arm64 images
(`macos-15` and `macos-26`) both cancelled three dispatches after fifteen
minutes with zero steps - "The job was not acquired by Runner of type hosted
even after multiple attempts" - while `macos-26-intel` had a machine in
eighteen seconds and ran the whole lane.

That lane has a shelf life worth knowing about: Flutter 3.50.2 still ships an
Intel host bundle, and Flutter has said future releases require Apple Silicon.
When the lane's Flutter version is next raised, check that the Intel bundle
still exists; if it does not, the image goes back to an arm64 one and the
queue comes back with it.

A new release defaults to `macos-15`. The lane derives Xcode from the runner
image unless the `xcode` input overrides it: `macos-15*` uses
`/Applications/Xcode_26.3.app` and `macos-26*` uses `/Applications/Xcode_26.6.app`.
Before selecting Xcode it checks that the path exists, so a runner/Xcode pair
that does not match fails in seconds with the installed Xcodes named. That
`macos-15` image has far more capacity than `macos-26`, whose macOS arm64 queue
cancelled two dispatches on 30 December after fifteen minutes each without ever
assigning a runner ("The job was not acquired by Runner of type hosted even
after multiple attempts"). Pass `runner: macos-26` only to patch a release
that was built there - the 1.0.0 line was, so its patches stay on that image.

What the repo already has, so Ali's steps below are the only ones left: the
`ios/` project with bundle id `com.jaylak.mobile`, the app icon set, the push
entitlement and the ar/en strings. There is no `Podfile`: every plugin is a
Swift Package, so the project resolves its iOS dependencies through Swift
Package Manager, and `IPHONEOS_DEPLOYMENT_TARGET = 15.0` comes from the three
build configurations in `Runner.xcodeproj`. A committed `Podfile` with no
committed `Podfile.lock` made `pod install` integrate the project on the runner
and then failed the build on "the sandbox is not in sync with the Podfile.lock",
so it is gone; nothing in the lane runs CocoaPods now.

What only Ali can supply, in the order it blocks a build:

1. **The Apple Developer Program and the team id.** Then set the variable
   `IOS_DEVELOPMENT_TEAM` (Membership details, 10 characters). Without it
   xcodebuild stops at "Signing for Runner requires a development team".
2. **A distribution certificate and an App Store provisioning profile for
   `com.jaylak.mobile`,** with push enabled. Base64 both into
   `IOS_CERTIFICATE_BASE64`, `IOS_CERTIFICATE_PASSWORD` and
   `IOS_PROVISION_PROFILE_BASE64`, and set `IOS_PROVISIONING_PROFILE_NAME` to
   the profile's exact name in the portal.
3. **An App Store Connect API key** (key id, issuer id, `.p8`) into the three
   `APPSTORE_CONNECT_*` secrets. Without it the IPA stays an artifact and
   nothing is uploaded; with it the run uploads the build.
4. **The app record in App Store Connect** for `com.jaylak.mobile`. Apple needs
   it before any build can be attached to an app, and it cannot be created
   without the API key above.
5. **`IOS_RELEASE_ENABLED` = `true`**, set last. Until then the lane does not
   run at all.

Run Actions -> **Shorebird release and patch (iOS)** -> Run workflow, mode
`release`. The version comes from `app/pubspec.yaml`, the same place the
Android lanes take it, so raise its build number for every build (see
"Running a release" above). `release_version` is only for a patch, where it
names the release phones are on. The first step lists, by name, every variable
and secret that is still missing, so a run does not stop at the first one; a
run that has everything prints `all iOS inputs are set`.

The lane needs no Mac of its own. A build off CI, on a Mac with Xcode, is the
other way to get the first signed IPA, and needs the same team id, certificate
and profile installed locally.

Three things in the project keep the extension buildable and uploadable; do not
undo them when editing `Runner.xcodeproj`:

- **Embed Foundation Extensions** sits right after **Embed Frameworks**, before
  **Thin Binary** and **Crashlytics**. A copy phase placed after those script
  phases makes Xcode 26 fail the archive with "Cycle inside Runner".
- The extension's base configuration (`Flutter/ExtensionSigning.xcconfig`)
  includes `Generated.xcconfig`, so its Info.plist gets the app's version.
  Without that include App Store Connect refuses the upload with a missing
  `CFBundleShortVersionString` in `NotificationService.appex`.
- `NotificationService/Info.plist` carries `CFBundleExecutable` and
  `CFBundleInfoDictionaryVersion`; App Store Connect refused 1.1.0+10 without
  them (errors 90056/90057/90360). `tools/check_ios_extension.py` checks all
  three in CI on every pull request and again on the runner before Shorebird
  builds.

Both release lanes check `shorebird releases list --json` before building: a
version that already exists for that platform, or that exists on the other
platform with a different Flutter version, stops the run before Xcode or Gradle
starts. `flutter_version` defaults to `3.50.2` on both lanes; keep them equal.
If a run fails after Shorebird has published the version (for example at the
App Store upload), raise the build number in `app/pubspec.yaml` before the next
attempt; the preflight refuses the old number.

## Not built here

- **An in-app "restart to update" prompt.** By default the patch downloads in
  the background and applies on the next launch, which needs no code. A prompt
  would need `shorebird_code_push`, a ViewModel, localized strings and a
  widget test, and it touches the app shell, so it belongs with the app work
  rather than with this wiring.
- **Play and App Store upload automation.** Both are manual for now.
- **Obfuscation.** Not enabled; if it is turned on later, patch debug info has
  to be handled with it.

## Cost, checked 4 Dec 2026

Source: https://shorebird.dev/pricing

- Hobby, $0: 5,000 patch installs a month.
- Pro, $20/month or $240/year: 50,000 patch installs a month.
- Business, $400/month: 1,000,000 patch installs a month.

Plans change on 14 Dec 2026: monthly prices stay the same, yearly plans get
cheaper, and every plan gets an app limit. Re-check the page before relying on
any of these numbers.

## Native Google sign-in needs a store release (4 Dec 2026)

The Android Google button uses the `google_sign_in` plugin (native account
picker, no browser page). A new plugin is native code, so it cannot be a
patch: it ships in the next `shorebird release`. A patch built from this code
onto an older release (for example 0.0.1+10) would call a plugin that build
does not contain, so never patch this change onto a release made before it.
The Google OAuth web client id is a public value, set as the repository
variable `GOOGLE_WEB_CLIENT_ID` and passed as a dart-define by the APK,
release and patch workflows. When it is empty the app keeps the browser
sign-in.
