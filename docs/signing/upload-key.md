# The Android upload key

Everything here is about the key that signs the `.aab` Google Play receives.
It is not the key Play uses to sign what reaches a phone: Play App Signing
re-signs with its own app signing key, and that key never touches this repo.

## What this app is

| | |
| --- | --- |
| Package | `com.jaylak.mobile` |
| Upload certificate subject | `CN=Jaylak Upload, O=Jaylak, C=EG` |
| SHA-1 | `9D:CC:A2:C1:36:5F:5F:0C:A2:48:1E:91:62:BC:16:70:62:51:53:34` |
| SHA-256 | `34:AE:D6:3A:B5:D1:04:DA:1F:15:5D:E6:44:2E:C0:13:49:14:AF:38:20:9C:7A:48:72:97:16:30:9B:D6:10:C0` |
| Valid | 4 Dec 2026 to 21 Apr 2054 |
| Public certificate | [`marketak-upload-cert-9dcc.pem`](marketak-upload-cert-9dcc.pem) |

The `.pem` beside this file is the public half only. It starts at
`-----BEGIN CERTIFICATE-----` and ends at `-----END CERTIFICATE-----` and
contains nothing else, which is what the Play Console accepts. Check it with:

```
openssl x509 -in docs/signing/marketak-upload-cert-9dcc.pem -noout -subject -fingerprint -sha1
```

## The private keystore is never committed

The keystore that holds this certificate is a file with a password. Anyone who
has it can sign an update Play will accept as this app, and there is no way to
tell a good update from a bad one after the fact. It is therefore not in this
repository, not in git history, and must never be added. What is in the
repository is the public certificate, which is safe to publish.

## Where the private key lives

The only copy this project has is the GitHub secret `ANDROID_KEYSTORE_BASE64`
(the keystore, `base64 -w0`), with three companion secrets that unlock it:

| Secret | What it is |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | the upload keystore, base64 encoded |
| `ANDROID_KEYSTORE_PASSWORD` | its store password |
| `ANDROID_KEY_ALIAS` | its key alias |
| `ANDROID_KEY_PASSWORD` | that key's password |

These four sign every build. The workflows that read them:

- `.github/workflows/android-aab.yml`, the bundle that goes to Play
- `.github/workflows/android-apk.yml`, the APK used for device and emulator checks
- `.github/workflows/shorebird-release-android.yml`, OTA releases
- `.github/workflows/signing-fingerprint.yml`, which only prints the SHA-1

Secrets are write-only: nobody, including whoever set them up, can read the
keystore back out of them. That is the risk in one sentence. **If that keystore
file exists nowhere else, then losing the secret loses the upload key**, and the
only recovery is another upload key reset in the Play Console. Keep an offline
copy somewhere that is not a CI secret. The public certificate here cannot
restore it; it can only identify it.

## History, briefly

Play pins upload certificate `8B:66:45:94:A2:D7:6D:47:89:AF:81:7A:2A:A3:5B:34:D9:00:47:36`
for `com.jaylak.mobile`. That certificate did not come from this repository:
every bundle built here is signed with the certificate in the table above, which
is what the fingerprint workflow printed on 4 Dec 2026, what the 2001 and 2002
bundles carry, and what the 0.1.0+3 bundle carries. Ali reports that the
versionCode 2 upload came from an older React Native build of the same package.
Because Play ties the app to the certificate of its first upload, the 0.1.0+3
upload was rejected with a signing-key mismatch, and a reset of the upload key
to the certificate in this directory was requested on 7 Dec 2026.

## Checking a build's signer

Before anything is uploaded:

```
keytool -printcert -jarfile app-release.aab
```

The `Owner:` and `SHA1:` lines must match the table above. The `android-aab`
workflow now does this for you: it prints the keystore fingerprint before it
builds, refuses the run when the `expected_signer_sha1` input is set and does
not match, and puts the finished bundle's signer SHA-1 and subject in the run
summary.
