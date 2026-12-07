# The Android upload key

Everything here is about the key that signs the `.aab` Google Play receives.
It is not the key Play uses to sign what reaches a phone: Play App Signing
re-signs with its own app signing key, and that key never touches this repo.

## What this app is

The certificate Play pins for `com.jaylak.mobile`, and the only one it accepts a
bundle from today:

| | |
| --- | --- |
| Package | `com.jaylak.mobile` |
| Upload certificate subject | every field empty except `C=US`, so the Play Console shows a blank subject |
| SHA-1 | `8B:66:45:94:A2:D7:6D:47:89:AF:81:7A:2A:A3:5B:34:D9:00:47:36` |
| SHA-256 | `96:A1:7D:4F:03:F4:82:FE:B3:1A:1F:70:71:CC:EE:0E:82:ED:A1:B1:57:09:4E:13:3F:DF:11:BA:54:AD:4A:B6` |
| Key alias | `4ed57f8d431bad0d3f76f4bfbb75fd4d` |
| Valid | 6 Jul 2026 to 21 Nov 2053 |
| Public certificate | [`marketak-upload-cert-8b66.pem`](marketak-upload-cert-8b66.pem) |

The `.pem` beside this file is the public half only. It starts at
`-----BEGIN CERTIFICATE-----` and ends at `-----END CERTIFICATE-----` and
contains nothing else, which is what the Play Console accepts. Check it with:

```
openssl x509 -in docs/signing/marketak-upload-cert-8b66.pem -noout -subject -fingerprint -sha1
```

## The private keystore is never committed

The keystore that holds this certificate is a file with a password. Anyone who
has it can sign an update Play will accept as this app, and there is no way to
tell a good update from a bad one after the fact. It is therefore not in this
repository, not in git history, and must never be added. What is in the
repository is the public certificate, which is safe to publish.

## Where the private key lives

There are two copies, and only one of them can be read back.

The GitHub secrets are the copy every build uses. They hold the `8B:66` keystore
and nothing else:

| Secret | What it is |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | the upload keystore, `base64 -w0` |
| `ANDROID_KEYSTORE_PASSWORD` | its store password |
| `ANDROID_KEY_ALIAS` | `4ed57f8d431bad0d3f76f4bfbb75fd4d` |
| `ANDROID_KEY_PASSWORD` | that key's password, which is a different string from the store password |

These four sign every build. The workflows that read them:

- `.github/workflows/android-aab.yml`, the bundle that goes to Play
- `.github/workflows/android-apk.yml`, the APK used for device and emulator checks
- `.github/workflows/shorebird-release-android.yml`, OTA releases
- `.github/workflows/signing-fingerprint.yml`, which only prints the SHA-1

Secrets are write-only: nobody, including whoever set them up, can read the
keystore back out of them.

The recoverable copies are in Ali's Instinct vault. They are logins because that
is the shape the vault has, so the field names do not describe the contents:

| Vault item | username field | password field |
| --- | --- | --- |
| `Jaylak Android upload keystore 8B66 (Play)` | the `8B:66` keystore, `base64 -w0` (2,928 characters, JKS) | its store password |
| `Jaylak Android upload keystore 8B66 key password` | the alias | its key password |
| `Jaylak Android upload keystore` | the `9D:CC` keystore, `base64 -w0` (3,512 characters, PKCS12) | its store password, which also opens the key |

Checked on 7 Dec 2026: both decode to keystores that open with the passwords
stored beside them, and `keytool -list -v` prints the subjects, aliases and
SHA-1s recorded in this document. These are the private keys behind the two
certificates, not copies of the public halves.

To rebuild `ANDROID_KEYSTORE_BASE64`, an agent with sandbox access to the vault
item runs
`vault write-file --key username --name "Jaylak Android upload keystore 8B66 (Play)"`,
which copies the base64 into a private file; that value goes into the secret
unchanged, and the item's password field is the value for
`ANDROID_KEYSTORE_PASSWORD`. The alias comes from the second item. Then run
`.github/workflows/signing-fingerprint.yml` and confirm it prints `8B:66` above
before any release build runs.

Two copies inside two systems is still thin. Keep a third copy offline, wherever
Ali keeps passwords, so that losing access to Instinct or to GitHub does not cost
an upload key reset. A public certificate cannot restore a key; it can only
identify one.

## History, briefly

The first upload of `com.jaylak.mobile`, versionCode 2, was signed with the
`8B:66` key above, from an older React Native build of the same package; Ali
reports that, and the certificate is the one Play pins, which is consistent with
it.

Every bundle this repository built before 7 Dec 2026 was signed with the other
key, `9D:CC`, because that is the keystore the secrets held: the 2001 and 2002
bundles, and 0.1.0+3. The 7 Dec 2026 upload of 0.1.0+3 was therefore rejected
with a signing-key mismatch.

On 7 Dec 2026 Ali requested an upload key reset to `9D:CC` and Play approved it,
then Ali cancelled the request the same day. So `8B:66` stays the registered
upload key and the four secrets hold that keystore.

0.1.0+3 was then rebuilt from the same code with `8B:66` and recorded as tag
`play-v0.1.0-3-8b66`, so the ledger says which key made which bundle: the
rejected 7 Dec attempt was tagged `play-v0.1.0-3` and was signed with `9D:CC`.

## The 9D:CC key is a spare

The `9D:CC` certificate (`CN=Jaylak Upload, O=Jaylak, C=EG`, valid 4 Dec 2026 to
21 Apr 2054, alias `upload`, PKCS12) is kept in the vault as the spare. Play will
not accept a bundle signed with it unless an upload key reset to it is requested
and approved, which is the thing Ali cancelled.

Its public half is [`marketak-upload-cert-9dcc.pem`](marketak-upload-cert-9dcc.pem).

## Checking a build's signer

Before anything is uploaded:

```
keytool -printcert -jarfile app-release.aab
```

The `SHA1:` line must be `8B:66:45:94:A2:D7:6D:47:89:AF:81:7A:2A:A3:5B:34:D9:00:47:36`,
and the `Owner:` line will look empty, which is correct for this certificate.
The `android-aab` workflow does the same check for you: it prints the keystore
fingerprint before it builds, refuses the run when the `expected_signer_sha1`
input is set and does not match, and puts the finished bundle's signer SHA-1 and
subject in the run summary.
