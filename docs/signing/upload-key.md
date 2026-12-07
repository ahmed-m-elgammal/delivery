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

There are two copies, and only one of them can be read back.

The GitHub secrets are the copy every build uses: `ANDROID_KEYSTORE_BASE64`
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
keystore back out of them.

The recoverable copy is in Ali's Instinct vault, as the login item
`Jaylak Android upload keystore`. It is a login because that is the shape the
vault has, so the fields are not what their names suggest:

| Vault field | What it holds |
| --- | --- |
| username | the whole keystore, `base64 -w0` (3,512 characters) |
| password | the store password that opens it |

Checked on 7 Dec 2026: decoded, it is a 2,632-byte PKCS12 keystore with alias
`upload`, and `keytool -list -v` prints exactly the subject and SHA-1 in the
table above. It is the private key behind that certificate, not a copy of the
public half.

To rebuild `ANDROID_KEYSTORE_BASE64` from it, an agent with sandbox access to
that vault item runs
`vault write-file --key username --name "Jaylak Android upload keystore"`, which
copies the base64 into a private file; that value goes into the secret
unchanged, and the item's password field is the value for
`ANDROID_KEYSTORE_PASSWORD`. The alias is `upload`. Then run
`.github/workflows/signing-fingerprint.yml` and confirm it prints the SHA-1
above before any release build runs.

One copy is still one account. Keep a third copy offline, wherever Ali keeps
passwords, so that losing access to Instinct does not cost another upload key
reset. The public certificate here cannot restore the key; it can only identify
it.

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

Play approved that reset. The registered upload certificate becomes the one in
the table above on 9 Dec 2026 at 11:05, so until that moment the app is still
pinned to `8B:66` and the bundle that exists today waits rather than being
rebuilt.

## The old 8B:66 key is a spare, not a signer

Ali keeps the keystore behind the old certificate in a backup zip: alias
`4ed57f8d431bad0d3f76f4bfbb75fd4d`, empty subject, valid 6 Jul 2026 to
21 Nov 2053, SHA-256
`96:A1:7D:4F:03:F4:82:FE:B3:1A:1F:70:71:CC:EE:0E:82:ED:A1:B1:57:09:4E:13:3F:DF:11:BA:54:AD:4A:B6`.

It signs nothing after 9 Dec 2026 at 11:05. From that moment the registered
upload certificate is the `9D:CC` one above, and a bundle signed with `8B:66`
is rejected the same way the 7 Dec upload was. Keep it as the record of what
the first upload was signed with; it is not a fallback, and the four secrets
must not point at it.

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
