# Crashlytics in the app: plan and grounds

Scope: the Flutter app only (`app/` and the packages it builds). Sentry for the
web dashboards is the other half of tasks 0.13 and is not touched here.

Status of this file: the plan for the Crashlytics PR (`crashlytics-init`). The
code sections below say what the branch does; the last sections say what is left
for Ali and what cannot be checked on Windows.

## 1. What is true today

| Fact | Where |
| --- | --- |
| Firebase is already initialised at startup in project `marketak-eg`, for Android and iOS only | `app/lib/main.dart:101`, `app/lib/firebase_options.dart`, `app/android/app/google-services.json`, `app/ios/Runner/GoogleService-Info.plist` |
| No crash SDK, and Analytics is off in the iOS config | `IS_ANALYTICS_ENABLED` is `false` in `GoogleService-Info.plist`; no `firebase_crashlytics` anywhere |
| There are no global error hooks: an uncaught Dart error is only printed | `main.dart` sets no `FlutterError.onError` and no `PlatformDispatcher.instance.onError` |
| Release builds are minified and shrunk; the direct Flutter APK/AAB lanes also obfuscate and split the Dart symbols out | `app/android/app/build.gradle.kts:94-99`, `.github/workflows/android-aab.yml:179-180`, `.github/workflows/android-apk.yml:106-108` |
| Shorebird is the lane that reaches stores; its release command passes no obfuscation flag | `.github/workflows/shorebird-release-android.yml:170` |
| iOS has no Podfile: every plugin is a Swift Package, so a Crashlytics run script must use the SPM path | `docs/ota-updates.md:209-214`, `app/ios/Runner.xcodeproj/project.pbxproj` |
| iOS Release already produces dSYMs and has no Crashlytics run script | `DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym"` in the Release config; build phases at `project.pbxproj:169-176` |
| CI builds with Flutter 3.50.2 and gates analyze, tests, the 350-line cap and hardcoded strings | `.github/workflows/ci.yml:403` and the checks in section 1 of `ci.yml` |
| This Windows checkout has Flutter 3.41.9 (Dart 3.11.5), below the app's `sdk: '>=3.13.0'` floor, so no `pub get`, analyze or test can run here | local toolchain; CI is the compiler |
| Every store answer today says there is no crash reporter | `app/ios/Runner/PrivacyInfo.xcprivacy`, `docs/app-store/app-privacy.md:52`, `packages/legal/assets/legal/privacy.en.md:21` and `privacy.ar.md:21` |
| The stack already allows it and it costs nothing | `docs/tech-stack-v1.1.md:37`, `docs/hosting-free-tiers-v1.1.md:19,58` |

## 2. Decisions

D1. **Uncaught errors only.** `FlutterError.onError` and
`PlatformDispatcher.instance.onError` go to Crashlytics. Handled failures stay
handled: network and backend failures are already localized states in the
ViewModels, and reporting them would flood the dashboard and put order data in
third-party storage.

D2. **Release builds only.** Collection is enabled when `kReleaseMode` is true,
so debug and profile runs never appear in the console. Cost of this choice: the
setup is tested with a release build, not with `flutter run`. On Android the
native SDK is on by default until the first Dart call disables it in debug, so a
crash in the first second of a debug run can still be queued; see section 7 if
that ever becomes noise.

D3. **No account identifier and no PII.** `setUserIdentifier` is not called, and
no order, phone, address or email may go into `setCustomKey`. One custom key,
`backend` (`live` or `demo`), is set once at startup: the same Firebase app
serves test and demo builds, so the key is what tells them apart in the console.
Crash data is therefore not linked to a person in the store label.

D4. **No Analytics and no breadcrumb logs.** Firebase Analytics is off and stays
off: turning it on would change the App Privacy answers and add an event stream
nobody asked for. A crash report therefore has a stack trace and device/app
versions, but no trail of what the user did.

D5. **No opt-out switch in v1.** Crash diagnostics are not analytics and carry no
identity. If the policy or a regulator asks later, the switch is a settings row
and one call, not a redesign.

D6. **No non-fatal reporting in v1.** A curated set (for example an unexpected
exception while placing an order) can come later with its own test and a review
that it carries no PII.

D7. **Crashlytics is the crash reporter.** Sentry stays a dashboards tool; the two
must not be mixed in the app.

## 3. The change, file by file

1. `app/pubspec.yaml`: add `firebase_crashlytics: ^6.2.0`. It requires Flutter
   >= 3.44 / Dart ^3.12 and `firebase_core ^5.1`, which fits the pinned
   `>=5.2.0 <5.3.0`. `app/pubspec.lock` takes the two new entries from pub.dev's
   published versions and hashes, because this checkout's Flutter cannot run
   `pub get` (section 1); CI's `flutter pub get` is the confirmation.
2. `app/lib/main.dart`, after `Firebase.initializeApp` and before `runApp`:

   ```dart
   await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(
     kReleaseMode,
   );
   FirebaseCrashlytics.instance.setCustomKey(
     'backend',
     _supabaseUrl.isEmpty ? 'demo' : 'live',
   );
   if (kReleaseMode) {
     FlutterError.onError = (details) {
       FlutterError.presentError(details); // keep the console and red screen
       FirebaseCrashlytics.instance.recordFlutterFatalError(details);
     };
     PlatformDispatcher.instance.onError = (error, stack) {
       FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
       return true;
     };
   }
   ```

   `main.dart` is 308 lines; this keeps it under the 350 cap. No ViewModel or
   feature module imports Firebase: the composition root is the only place that
   does.
3. `app/android/settings.gradle.kts`: add
   `id("com.google.firebase.crashlytics") version "3.0.8" apply false`. That
   plugin needs Gradle 8.0+, AGP 8.1+ and google-services 4.4.1+; this repo runs
   Gradle 9.5, AGP 9.3.1 and google-services 4.6.0.
4. `app/android/app/build.gradle.kts`: apply the plugin next to
   `com.google.gms.google-services`. That plugin is what uploads `mapping.txt`
   for every release build, so R8 frames are retraced. No `dependencies` block
   change: the Dart plugin carries the Android SDK. `proguard-rules.pro` needs
   nothing; Firebase ships consumer rules (the file already says not to keep an
   SDK wholesale).
5. `app/ios/Runner.xcodeproj/project.pbxproj`: add a Crashlytics run-script
   build phase as the **last** phase of the Runner target (after "Thin Binary"),
   with the Swift Package Manager path Firebase documents:
   `"${BUILD_DIR%/Build/*}/SourcePackages/checkouts/firebase-ios-sdk/Crashlytics/run"`,
   and the input paths for the dSYM, the built `GoogleService-Info.plist` and the
   executable. The script no-ops on debug builds; Release already builds dSYMs.
   Also confirm the target links with `-ObjC`, which Firebase's SPM guide asks
   for; the project has no `OTHER_LDFLAGS` override today, so this is a check on
   the first macOS build rather than a change made blind.
6. No change to `google-services.json`, `GoogleService-Info.plist`,
   `firebase_options.dart`, the Android manifest or `Info.plist`: Crashlytics
   needs no key of its own, and collection is controlled at runtime (D2).

## 4. Privacy, store and legal: same PR, not a follow-up

Shipping the SDK makes three current statements false, so they move in the same
commit. Anything less ships a policy that lies.

1. `app/ios/Runner/PrivacyInfo.xcprivacy`: add
   `NSPrivacyCollectedDataTypeCrashData` (not linked, not tracking, purpose
   App Functionality) and update the comment that lists the declared types. The
   Crashlytics SDK ships its own manifest for the required-reason APIs it calls,
   like the other plugins.
2. `docs/app-store/app-privacy.md`: the Diagnostics row changes from "Not
   collected" to Crash Data (crash traces, device model, OS and app version);
   the partner table gains Firebase Crashlytics; add a Google Play **Data
   safety** section: Crash logs collected, not shared, encrypted in transit, not
   optional. The "no third-party analytics" sentence stays true and stays.
3. `packages/legal/assets/legal/privacy.en.md` and `privacy.ar.md`, same date:
   section 2's collection list gains crash diagnostics (stack trace, device
   model, OS and app version, and that it carries no name, phone, address or
   order text); the "no crash-reporting or analytics data sent anywhere" clause
   in section 2 becomes "no analytics" only; section 3 gains "to find and fix
   faults"; section 14's "no third-party analytics" line is unchanged and still
   true.
4. `docs/app-store/review-notes.md`: the "no analytics, no tracking" line stays;
   add that crash reports are sent to find and fix faults, so a reviewer reading
   the privacy label and the notes sees the same app.
5. `tasks.md` 0.13: note that Crashlytics is done and Sentry for web is still
   open. The box stays unticked until Sentry lands.

## 5. Readable stack traces (why this is the analysis part)

A crash report is only worth the console space if its frames can be read.

- **Android, R8.** Automatic once the Crashlytics Gradle plugin is applied:
  `mapping.txt` is uploaded per release build, and Android Studio and the
  Play Console retrace with the same file.
- **Android, Dart.** The proof lanes build with `--obfuscate
  --split-debug-info=build/symbols`, so Dart frames are unreadable until the
  symbols are uploaded:
  `firebase crashlytics:symbols:upload --app=<appId> app/build/symbols`
  (Firebase CLI 11.9+). `android-aab.yml` already keeps the symbols as a build
  artifact (step "the Dart symbols", around line 240) but does not upload them.
- **The missing secret.** That upload needs Firebase CLI auth in Actions:
  a service-account JSON in `GOOGLE_APPLICATION_CREDENTIALS` (preferred) or the
  legacy `FIREBASE_TOKEN`. The repo has no such secret; the existing Firebase
  service account lives only in Supabase's secrets for `send-push`. This is
  phase 2 and needs Ali (section 7). Until then the artifact plus
  `docs/dart-symbols.md` (`flutter symbolize -i ... -d ...`) is the fallback.
- **Shorebird.** Its release command passes no `--obfuscate` flag. Confirm on
  the first real release whether Dart frames arrive readable and whether a
  symbols directory is produced; if either answer is no, the same phase-2 upload
  belongs in that lane too.
- **iOS dSYMs.** The run script handles the app's dSYMs; Flutter's Dart symbols
  are uploaded automatically by the Crashlytics Flutter plugin (3.3.4+, we take
  6.2.0). Verified only on a real TestFlight build.

## 6. Verification

- CI: `flutter pub get` resolves the lock, `flutter analyze` and `flutter test`
  are clean for `app/` and every package, the size and string gates still pass.
  This Windows machine cannot run them (section 1).
- Android: build a release APK, add a throw temporarily (not committed), run it,
  restart, and find the crash in the Crashlytics console within five minutes.
  Check a frame is retraced by R8. Remove the temporary throw; no crash button
  ships.
- Debug: force the same error on a debug build and confirm nothing arrives.
- iOS: round is blocked on macOS and the switched-off lane; on the first
  TestFlight crash, confirm the report and the dSYM upload line in the build log.
- Console: the report is grouped under version `1.0.0+4` (or whatever
  `app/pubspec.yaml` says), and a crash from a Shorebird patch shows the same
  version as its base release.

## 7. Open, and for Ali

1. **Firebase CLI credential for Dart symbols** (section 5). Without it, only
   native and R8 frames are readable on Android. Recommendation: a
   service-account JSON in Actions secrets, scoped to the Firebase project.
2. Collection in profile builds? Recommendation: no (D2).
3. In-app opt-out? Recommendation: no in v1 (D5).
4. Analytics for breadcrumbs? Recommendation: no (D4).
5. Account id on reports, to answer "who crashed"? Recommendation: no (D3);
   support can ask the customer for the time instead.
6. Full native opt-in for debug (manifest/plist flag) if debug noise ever
   appears. Not needed now (D2).
7. Alerting. Crashlytics has velocity alerts in the console; no email or chat
   integration is set up. Decide later whether Ali wants one, and on what plan.
8. Sentry for the dashboards: the rest of task 0.13.

## 8. Risks

- `com.google.firebase:crashlytics` Gradle plugin 3.0.8 (August 2026) is not yet
  proven against AGP 9.3.1 and Gradle 9.5. If the release build breaks, Firebase
  documents 2.9.9 for older Gradle; pin that and say why in the PR.
- iOS cannot be built or checked here. The run script and `-ObjC` are reviewed by
  eye until the macOS lane runs; a broken phase fails the archive, not the app.
- A crash in the first moments of launch, before Dart has run, can be missed on
  iOS because Firebase is configured from Dart, and on Android it is collected
  even in debug before the runtime switch runs. Both are accepted limits.
- Shorebird patches share the base version and build number, so a crash from a
  patch is grouped with the build it patched. The patch number is not visible in
  Crashlytics.
- Crashlytics keeps crash data for 90 days (Firebase default); the policy says
  what is collected, not a retention period, which is consistent with the rest
  of the policy.
- A bug that is caught and shown as a localized failure never reaches
  Crashlytics. Those still need the server logs; Crashlytics is not a substitute
  for them.
