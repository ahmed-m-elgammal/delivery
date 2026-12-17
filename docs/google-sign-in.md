# Google sign-in: the flow, the client ids, and what only Ali can change

Checked 14 Dec 2026 against `main` (921f7258), against the build log of the
last Play upload (`Android App Bundle (Play)` run 49335932802, tag
`play-v1.0.0-4`), and against live requests to the test project's auth server.
Everything marked **needs a phone or the console** could not be proved from
outside; nothing else here is a guess.

## 1. Which flow the app uses, and where it is chosen

| Platform | Flow | Where it is chosen |
| --- | --- | --- |
| Android, build with `GOOGLE_WEB_CLIENT_ID` | native account picker (`google_sign_in` 7), the ID token goes to Supabase | `SupabaseAuthBackend.connect`, the `defaultTargetPlatform == android && webClientId.isNotEmpty` branch, which builds a `NativeGoogleIdTokenSource` |
| Android, build with no client id | browser OAuth through Supabase | same `if`: `googleNative` stays null |
| iOS | browser OAuth through Supabase; there is no native path in the code at all | the same `if` never matches iOS |

Android never shows a browser page when the client id is set: Ali's call on
14 Dec 2026 ("the native picker is the only acceptable path there"), so a
picker that Google refuses is a failure on the screen, not a second attempt
somewhere else. The browser branch stays only for a build with no
`GOOGLE_WEB_CLIENT_ID`, which no release lane produces.

The browser flow, in order: `signInWithOAuth(provider, redirectTo:
AuthConfig.redirectUrl, authScreenLaunchMode: LaunchMode.externalApplication)`
opens the system browser on `https://<ref>.supabase.co/auth/v1/authorize` →
Supabase answers 302 to `accounts.google.com` → Google returns to
`https://<ref>.supabase.co/auth/v1/callback` → Supabase redirects to
`com.jaylak.mobile://login-callback/?code=…` → the app exchanges the code
(PKCE) and emits `signedIn`, which is what ends the wait in
`SupabaseAuthGateway`.

## 2. Every client id the app needs, and where each comes from

| Client | Where it lives | Who reads it | Needed today? |
| --- | --- | --- | --- |
| **Web (server) client id** `790882615113-k694o2meha6dvd1lt07o9kgrsoc5cc1v.apps.googleusercontent.com` | Google Cloud project **790882615113** | Supabase's Google provider (with its secret), and the app as `serverClientId` on Android | Yes, both platforms |
| **Android client** (package `com.jaylak.mobile` + certificate SHA-1) | Google Cloud project 790882615113 | Google, when the native picker asks for a token. The app never passes it | Only for the native picker |
| **iOS client** | not created | nothing | No. The app has no native iOS path, so no iOS client id and no `GIDClientID` in `Info.plist` |
| **Client secret** | Supabase dashboard only, never the repo | Supabase | Yes |

The web client id is the only one the app is given, through the repository
variable `GOOGLE_WEB_CLIENT_ID`. It is a public value: it ships inside the app
and inside the dashboard bundle.

The app's Firebase config is a **different** Cloud project: `google-services.json`
says project number `283007295790` (`marketak-eg`) and carries
`"oauth_client": []`, no OAuth clients at all. So nothing in the app's own
Firebase project can serve as the Android client for the web client id above.
Both clients have to sit in 790882615113.

## 3. What the lanes actually pass

| Lane | `GOOGLE_WEB_CLIENT_ID` |
| --- | --- |
| `android-aab.yml` (Play) | yes, checked in run 49335932802: `GOOGLE_WEB_CLIENT_ID: 790882615113-…`, `backend in the bundle: fvfmxmvfnzqfpfbztpuw.supabase.co (app_env=test)`, `signer SHA-1 8B:66:45:94:…` |
| `android-apk.yml` | yes, and it prints the mode: `Google sign-in: native (needs the Android OAuth client SHA-1 to match the signing key)` |
| `shorebird-release-android.yml`, `shorebird-patch.yml` | yes, and both refuse to build when it is empty |
| `shorebird-release-ios.yml` | **no**, and it does not matter: the define is read only inside the Android branch of `SupabaseAuthBackend.connect`, so on iOS it changes nothing. Adding it there would only make the lane look configured for a path that does not exist |

## 4. What Supabase expects, and what it answers today

For the test project (`https://fvfmxmvfnzqfpfbztpuw.supabase.co`), checked with
the public publishable key only, no login, nothing changed:

- `GET /auth/v1/settings` → `"google": true`, `"anonymous_users": true`,
  `"apple": false`. The Google provider is on. Apple's is still off, which is
  its own lane.
- `GET /auth/v1/authorize?provider=google&redirect_to=com.jaylak.mobile://login-callback/`
  → `302` to
  `https://accounts.google.com/o/oauth2/v2/auth?client_id=790882615113-…&redirect_uri=https://fvfmxmvfnzqfpfbztpuw.supabase.co/auth/v1/callback&response_type=code&scope=email profile`.
- That Google URL fetched with no cookie shows the ordinary "Sign in" page. The
  same URL with an unregistered `redirect_uri` answers
  `redirect_uri_mismatch` / "Access blocked", so the probe does discriminate:
  the web client really does have `https://fvfmxmvfnzqfpfbztpuw.supabase.co/auth/v1/callback`
  registered.
- The redirect allow list was read on 4 Dec 2026 by the "Auth probe" workflow
  (run 47342867245) and held `com.jaylak.mobile://login-callback/`,
  `marketak-dashboard.pages.dev` and
  `https://marketak-dashboard.pages.dev/reset-password/`. **Not re-read since**:
  the allow list needs the management API token, which lives only in CI. If it
  has been emptied, the browser flow still completes on Google's side and
  Supabase then sends the user to the Site URL instead of the app.

So the Supabase ↔ Google leg of the browser flow is configured correctly for
the test project. The break was not there.

## 5. The deep link, in three places

`com.jaylak.mobile://login-callback/` is one value with three homes, and
`app/test/redirect_url_test.dart` fails if the first two drift:

1. `AuthConfig.redirectUrl` (`packages/auth/lib/src/data/auth_config.dart`).
2. `AndroidManifest.xml`, the intent-filter `scheme=com.jaylak.mobile`,
   `host=login-callback`.
3. `Info.plist`, `CFBundleURLTypes` → `com.jaylak.mobile`.

Supabase's redirect allow list is the fourth place, and the provider does not
hold it: Google only ever returns to the Supabase callback above.

## 6. What the user sees when it fails

Before this change, on iOS: the Google page opened inside an in-app Safari view
(`url_launcher_ios` sends `LaunchMode.platformDefault` to
`openUrlInSafariViewController` for any `https` URL, and `supabase_flutter`
only forces the system browser for Google **on Android**). That Safari view
cannot hand a custom scheme back to the app, so the code never arrived. The
button spun for the full 2 minutes of `AppDuration.signInWait`, then the wait
ended as `AuthCancelled`, and the login screen deliberately says nothing when
it sees a cancel. Net effect: a sign-in that could never work, and no message
at all.

Before this change, on Android with the native picker: `GoogleSignInException`
was flattened to `AuthFailed`, which does draw "Sign-in didn't go through.
Please try again.", but the plugin's own words (`No credential available: …`,
`serverClientId must be provided on Android`, the provider configuration
message) were thrown away, so nothing on the device said what was wrong.

Now: the browser flow opens the system browser, which does hand the deep link
back; a wait that ends with no session is a failure, so the line appears
instead of silence; and every plugin failure is printed to the device log as
`Google sign-in failed: <code> <description>` before it is mapped.

When the Android picker refuses, the user sees the ordinary failure line
("Sign-in didn't go through. Please try again.") at once: the picker throws
before the round-trip wait starts, so nothing spins for two minutes first.
The reason itself is in the log line, because the screen cannot say more
without leaking a developer message to a customer.

One trap sits under all of that. Google reports a misconfigured Android
client as a **cancellation**, and a cancellation is the one outcome the login
screen deliberately stays quiet about, so the worst mistakes were invisible
twice over. The app now measures how long the picker had to be on screen:
a cancel that arrives in under a second, before any picker could have been
drawn, is a failure, and it is logged with its code and description like
everything else. A cancel after that is the user closing the picker, and
stays quiet. `AppDuration.googlePickerCancelFloor` holds the boundary.

## 7. The trap: Play re-signs the app

An Android OAuth client is bound to the package name and to the SHA-1 of the
certificate the **installed** app is signed with.

- The upload key is `8B:66:45:94:A2:D7:6D:47:89:AF:81:7A:2A:A3:5B:34:D9:00:47:36`
  (`docs/signing/upload-key.md`), and the AAB log of the last Play upload
  confirms it is the signer of the file that was uploaded.
- Play then re-signs the delivered app with the **Play App Signing** key, which
  is a different certificate with a different SHA-1. That is not optional for a
  new app.
- So a client registered against `8B:66` matches the APK the APK lane builds
  and does not match anything a customer installs from Play.

Measured on 17 Dec 2026, on the installed Play build (`com.jaylak.mobile`
1.0.0+5), with `apksigner`:

```
D7:D1:00:40:A0:6E:46:AC:31:D4:11:54:27:39:88:BD:5C:E5:A1:5
DN: CN=Android, O=Google Inc.
```

That is Play's certificate, and it is neither the upload key above nor the
fingerprint Play Console showed under "app signing key" that day. Two Play-side
certificates is what key rotation looks like from the device, and the device is
the only place the answer is authoritative: **read the fingerprint off the
installed APK** (`apksigner verify --print-certs <apk>`) rather than off the
console, and register every certificate that appears.

What the mismatch looked like in the app, for the next person: the picker never
drew, logcat said `UNREGISTERED_ON_API_CONSOLE` ("This android application is
not registered to use OAuth2.0 ..."), and the exception arrived as a
*cancellation* after 24 seconds - which the old timing rule in
`google_id_token_source.dart` read as the user closing the picker, so the screen
stayed silent. That rule is gone: a cancel carrying that message is now a
configuration failure with its own line on the login screen.

`docs/production-go-live.md` part 5 used to say the `8B:66` key is the one to
register, which is exactly this trap; it now says both.

## 8. What only Ali can change, in the order they block sign-in

1. **Register the Play App Signing SHA-1** in the Android OAuth client for
   `com.jaylak.mobile`: Play Console → the app → Test and release → Setup →
   App signing → the SHA-1 under "App signing key certificate". This is the one
   that makes the native picker work for Play installs. Keep the upload key's
   `8B:66` SHA-1 on the same client if the CI-built APKs should keep working.
   Until it is registered, the picker refuses on every Play install and the
   login screen shows its failure line; nothing falls back to a browser page
   on Android, by Ali's decision.
2. **Confirm the Android client exists in Cloud project 790882615113**, the
   project that owns the web client id, not in the Firebase project
   `marketak-eg` (283007295790). An Android client in the Firebase project does
   nothing for the picker, because the picker asks for a token for the web
   client id.
3. **Confirm the Google provider's redirect allow list still holds
   `com.jaylak.mobile://login-callback/`** (Authentication → URL Configuration).
   The browser flow on both platforms depends on it, and it is the one setting
   nothing in the repo can read.
4. **The client secret** stays in the Supabase dashboard; nothing else to do
   unless the web client id is ever replaced.

## 9. How to check each one without a phone

- Provider on, and the authorize redirect: the two `curl` calls in section 4,
  with `apikey: <the project's publishable key>`.
- The web client's registered redirect: fetch the Google authorize URL from
  section 4 with no cookie. A sign-in page means registered;
  `redirect_uri_mismatch` means the callback URI is missing in the console.
- The allow list: Actions → "Auth probe" → Run workflow, which prints
  `uri_allow_list` and changes nothing.
- The certificate the installed app carries: `keytool -printcert -jarfile` on
  the APK from Play, or the Play Console page named in section 8.
- What the picker said on a real device: `adb logcat | grep 'Google sign-in'`.
  Every plugin failure prints its code, how long the picker was up, and its
  description, cancellations included. `No credential available`, the
  provider configuration message, or a `canceled` that came back in a few
  milliseconds all mean the Android client does not match the installed app;
  the console page in section 8 is where that is fixed.
