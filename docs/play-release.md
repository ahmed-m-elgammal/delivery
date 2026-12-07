# Play release: the bundle, and the one switch between test and production

Checked 7 December 2026 against the sources at the end. Store rules move on a
yearly cadence, so re-read the requirement pages before a submission rather
than trusting this file.

The app is `com.jaylak.mobile`. The upload key is the persistent one in the
`ANDROID_*` repository secrets, the same key the APK workflow uses, so a build
from either workflow installs over the other.

## The bundle

`.github/workflows/android-aab.yml` builds the file Play takes:

    Run workflow, app_env = test (or prod), flutter_version = 3.50.2

What it does that a plain `flutter build appbundle` does not:

- **Fails without the upload key.** `-PrequireUploadKey=true` makes
  `app/android/app/build.gradle.kts` refuse to fall back to the debug keys.
- **Refuses a versionCode it has already built.** The build number lives in
  `app/pubspec.yaml` as `version: <name>+<code>`, and every successful build is
  tagged `play-v<code>`. A number that is tagged, or not above the highest tag,
  stops the run before Gradle starts. Play itself rejects a reused versionCode;
  this catches it in seconds instead of after a build.
- **Proves the file.** `jarsigner` shows the upload-key certificate, the
  backend host is grepped out of `base/lib/arm64-v8a/libapp.so`, and
  `bundletool validate` gives Play's own verdict on the bundle. The run summary
  prints package, versionName, versionCode, minSdk, targetSdk and the ABIs
  inside, and `bundletool get-size total` estimates the download per ABI.
- **Keeps the Dart symbols.** An obfuscated build cannot be read without them;
  they ship in the artifact as `dart-symbols-<versionCode>.zip`.

No `--split-per-abi`: an `.aab` carries every ABI in one file and Play serves
the split each phone needs. The ABI splits are what `android-apk.yml` produces
for sideloading, and they are a different artifact on purpose.

Raising the version: edit `app/pubspec.yaml` to `0.0.1+2002`, commit, run the
workflow. Two uploads of the same version name need two different codes.

## Test and production: one switch

The app reads two values at build time, `SUPABASE_URL` and
`SUPABASE_PUBLISHABLE_KEY`, and both are public client values. Which pair gets
compiled in is the whole difference between a test build and a production one.

| | Test build | Production build |
| --- | --- | --- |
| workflow input | `app_env = test` | `app_env = prod` |
| secrets read | `SUPABASE_URL`, `SUPABASE_PUBLISHABLE_KEY` | `SUPABASE_PROD_URL`, `SUPABASE_PROD_PUBLISHABLE_KEY` |
| app code | unchanged | unchanged |

The workflow refuses to fall back across environments: if the pair it needs is
empty the run fails, because a production build that quietly pointed at the
test project would look right and be wrong.

**App code changes for the flip: none.** The switch is the input. That is
deliberate: a switch compiled into the build cannot be flipped by a phone or a
server, so a build in a tester's hands can never start writing to production.

**Secrets changes for the flip: none at the moment of the flip**, provided the
four `ANDROID_*` secrets and both Supabase pairs already exist. Add
`SUPABASE_PROD_URL` and `SUPABASE_PROD_PUBLISHABLE_KEY` once, from
`docs/production-go-live.md` part 3, before the day the production build runs.

### What else has to be true on the production side

- **Push.** `app/android/app/google-services.json` is one Firebase project. The
  production Supabase project's `send-push` function must use that same project
  (`FCM_SERVICE_ACCOUNT_JSON`), or a production build signs in and orders but
  never receives a push. Reusing the Firebase project is the cheap path; a
  separate production Firebase project means new config files and a new
  service account (`docs/production-go-live.md`, gap G).
- **Google sign-in.** If the production project uses its own OAuth client, the
  web client id in `GOOGLE_WEB_CLIENT_ID` and the Android client's SHA-1 (the
  upload key's, printed by the Shorebird workflow) must be registered for it.
- **The service area.** `service_area_city` and `service_area_governorate` are
  seeded per project (migration 0054), so production starts as Arish and North
  Sinai. Check them before the flip.

## What Play requires of the upload itself

- **App bundle, not APK.** New apps must be published as an `.aab`.
  <https://developer.android.com/guide/app-bundle>
- **Target API 36.** New apps and updates must target Android 16 from
  31 August 2026; an extension to 1 November 2026 can be requested in Play
  Console. `targetSdk` comes from Flutter and is 36.
  <https://developer.android.com/google/play/requirements/target-sdk>
- **Play App Signing.** A new app is enrolled automatically: Google holds the
  app signing key and signs the APKs it serves; the `ANDROID_*` key is only the
  upload key. If it is lost, request an upload key reset rather than making a
  new app. The fingerprint Google uses on devices is the app signing key's, not
  the upload key's, so register that one with API providers.
  <https://support.google.com/googleplay/android-developer/answer/9842756>
- **Closed testing before production**, for personal accounts created after
  13 November 2023: at least 12 testers opted in continuously for 14 days, then
  a production access application.
  <https://support.google.com/googleplay/android-developer/answer/14151465>

## Sources

- <https://support.google.com/googleplay/android-developer/answer/14151465>
- <https://support.google.com/googleplay/android-developer/answer/9842756>
- <https://developer.android.com/google/play/requirements/target-sdk>
- <https://developer.android.com/guide/app-bundle>
- <https://support.google.com/googleplay/android-developer/answer/13327111>
- <https://support.google.com/googleplay/android-developer/answer/1078870>
