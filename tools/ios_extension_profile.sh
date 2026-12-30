#!/usr/bin/env bash
# The NotificationService extension's App Store profile, from the App Store
# Connect API, with the key the lane already has for the upload.
#
# Why this exists: an app extension is its own app id (com.jaylak.mobile.
# NotificationService) and cannot be signed with the app's profile, so without
# its own profile the archive stops at "Signing for NotificationService requires
# a development team" - which is what happened to every iOS release from 25
# December on. Making a person create one in Apple's UI for every extension the
# app ever grows is the thing this replaces.
#
# The order is deliberate: every READ happens first, so a key whose role cannot
# manage provisioning fails before it creates anything. A profile is created
# only when the reads succeed and only when nothing usable exists, because
# Apple allows two App Store profiles per bundle id and a create-on-every-run
# step dies on the third run.
#
# Inputs (environment): KEY_ID, ISSUER_ID, KEY_P8 (path to the .p8),
# BUNDLE, PROFILES_DIR, and the optional fallback FALLBACK_NAME/FALLBACK_FILE.
# Output: "name=<profile name>" and "source=api|repository" on stdout, and the
# .mobileprovision written into PROFILES_DIR.
set -euo pipefail

API=https://api.appstoreconnect.apple.com/v1

say() { echo "$*" >&2; }

fallback() {
  if [ -n "${FALLBACK_NAME:-}" ] && [ -n "${FALLBACK_FILE:-}" ]; then
    printf '%s' "$FALLBACK_FILE" | base64 --decode > "$PROFILES_DIR/extension.mobileprovision"
    say "extension profile: $FALLBACK_NAME (from the repository variable)"
    echo "name=$FALLBACK_NAME"
    echo "source=repository"
    exit 0
  fi
  echo "::error::$1" >&2
  echo "::error::The lane could not provision the extension's profile from the App Store Connect API, and there is no IOS_PROVISIONING_PROFILE_NAME_EXTENSION variable and IOS_PROVISION_PROFILE_EXTENSION_BASE64 secret to fall back on. Either give the App Store Connect key a role that can manage provisioning (Admin or App Manager), or create the profile for $BUNDLE in the Apple Developer portal and store it as that variable and secret." >&2
  exit 1
}

jwt() {
  python3 - "$KEY_ID" "$ISSUER_ID" "$KEY_P8" <<'PY'
import base64, json, subprocess, sys, time
kid, iss, key = sys.argv[1], sys.argv[2], sys.argv[3]
def b64(b):
    return base64.urlsafe_b64encode(b).rstrip(b'=').decode()
head = b64(json.dumps({"alg": "ES256", "kid": kid, "typ": "JWT"}, separators=(',', ':')).encode())
now = int(time.time())
pay = b64(json.dumps({"iss": iss, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"}, separators=(',', ':')).encode())
der = subprocess.run(["openssl", "dgst", "-sha256", "-sign", key],
                     input=("%s.%s" % (head, pay)).encode(),
                     capture_output=True, check=True).stdout
# openssl emits a DER ECDSA signature; JWT wants the raw r||s pair
i = 2 if der[1] < 0x80 else 2 + (der[1] & 0x7f)
rlen = der[i + 1]
r = der[i + 2:i + 2 + rlen]
j = i + 2 + rlen
slen = der[j + 1]
s = der[j + 2:j + 2 + slen]
raw = r.lstrip(b'\x00').rjust(32, b'\x00') + s.lstrip(b'\x00').rjust(32, b'\x00')
print("%s.%s.%s" % (head, pay, b64(raw)))
PY
}

# api METHOD PATH [curl args...] -> body in $RESP, status in $STATUS
#
# Two globals rather than stdout on purpose. It used to print the body and set
# STATUS, and every caller wrote BODY=$(api ...): a command substitution is a
# subshell, so STATUS never reached the caller and the first case "$STATUS"
# died on "STATUS: unbound variable" under set -u - before Apple was asked
# anything. That is the second bug this step never got to show, because no run
# has ever reached it.
STATUS=""
RESP=""
RESPFILE=$(mktemp)
api() {
  # The method is taken off the front of the arguments, not handed to curl.
  # It used to be: curl -o file "$@" with "$@" = GET URL, and curl reads every
  # non-option argument as a URL - so it tried to fetch the host "GET" (status
  # 000, and that is where the 000 came from), then fetched the real URL and
  # wrote that body to stdout instead of the file. Every call was a GET for the
  # same reason, including the POSTs. Two runs died on the symptom before the
  # cause showed itself as "000{ ... }200" in the status.
  local method="$1"
  shift
  if [ "$method" = "GET" ]; then
    STATUS=$(curl -s -o "$RESPFILE" -w '%{http_code}' \
      -H "Authorization: Bearer $TOKEN" -H 'Accept: application/json' "$@")
  else
    STATUS=$(curl -s -o "$RESPFILE" -w '%{http_code}' -X "$method" \
      -H "Authorization: Bearer $TOKEN" -H 'Accept: application/json' "$@")
  fi
  RESP=$(cat "$RESPFILE")
}

body_error() { printf '%s' "$1" | head -c 400; }

if [ -z "${KEY_ID:-}" ] || [ -z "${ISSUER_ID:-}" ] || [ -z "${KEY_P8:-}" ]; then
  fallback "no App Store Connect API key on this repository (APPSTORE_CONNECT_KEY_ID, APPSTORE_CONNECT_ISSUER_ID, APPSTORE_CONNECT_KEY_P8_BASE64)"
fi
mkdir -p "$PROFILES_DIR"

TOKEN=$(jwt)

# ---- reads ---------------------------------------------------------------
api GET "$API/bundleIds?filter%5Bidentifier%5D=$BUNDLE&limit=1"
BODY=$RESP
case "$STATUS" in
  200) ;;
  401|403) fallback "the App Store Connect key cannot read bundle ids (HTTP $STATUS). Apple said: $(body_error "$BODY")" ;;
  *) fallback "reading bundle ids from App Store Connect failed (HTTP $STATUS): $(body_error "$BODY")" ;;
esac
# The parse is defensive on purpose: on 52771160702 this line died with
# "JSONDecodeError: Extra data" and the log said nothing about what Apple
# actually sent, which cost a whole run to not learn. It now names the body.
BID=$(printf '%s' "$BODY" | python3 -c '
import json, sys
raw = sys.stdin.read()
try:
    data = json.loads(raw).get("data", [])
except Exception as exc:
    sys.stderr.write("::error::the bundle id list did not come back as JSON: %s\n" % exc)
    sys.stderr.write("the body was: %s\n" % " ".join(raw.split())[:500])
    sys.exit(3)
print(data[0]["id"] if data else "")
')
if [ -n "$BID" ]; then say "bundle id $BUNDLE exists ($BID)"; else say "bundle id $BUNDLE is not registered yet"; fi

api GET "$API/certificates?filter%5BcertificateType%5D=DISTRIBUTION&limit=200"
BODY=$RESP
[ "$STATUS" = "200" ] || fallback "listing certificates failed (HTTP $STATUS): $(body_error "$BODY")"

# the certificate the runner actually holds, matched by SHA-1: a profile made
# against a certificate this build cannot sign with is worse than no profile
INSTALLED=$(security find-identity -v -p codesigning | sed -n 's/^ *[0-9]*) \([0-9A-F]\{40\}\).*/\1/p' | head -1)
[ -n "$INSTALLED" ] || fallback "no code-signing identity is installed on the runner, so no profile could be created against one"
# The body goes through a file, not a pipe: `python3 - args <<'PY'` reads the
# program itself from stdin, so a body piped in beside the heredoc is empty by
# the time json.load looks at it. Same fault in the profile match below.
RESPFILE=$(mktemp)
printf '%s' "$BODY" > "$RESPFILE"
CERT=$(python3 - "$INSTALLED" "$RESPFILE" <<'PY'
import base64, hashlib, json, sys
want = sys.argv[1].replace(":", "").upper()
for c in json.load(open(sys.argv[2]))["data"]:
    if hashlib.sha1(base64.b64decode(c["attributes"]["certificateContent"])).hexdigest().upper() == want:
        print(c["id"])
        break
PY
)
rm -f "$RESPFILE"
if [ -n "$CERT" ]; then say "certificate: $INSTALLED matches an App Store Connect certificate, id $CERT"; else say "certificate: $INSTALLED is not among the distribution certificates of the account"; fi
[ -n "$CERT" ] || fallback "the certificate installed on the runner ($INSTALLED) is not one App Store Connect returns for this account, so a profile created now could not sign the build"

api GET "$API/profiles?filter%5BprofileType%5D=IOS_APP_STORE&limit=200"
BODY=$RESP
[ "$STATUS" = "200" ] || fallback "listing profiles failed (HTTP $STATUS): $(body_error "$BODY")"
RESPFILE=$(mktemp)
printf '%s' "$BODY" > "$RESPFILE"
CANDS=$(python3 - "$BUNDLE" "$RESPFILE" <<'PY'
import json, sys
bundle, path = sys.argv[1], sys.argv[2]
for p in json.load(open(path))["data"]:
    a = p.get("attributes", {})
    if a.get("name", "").startswith(bundle) and a.get("profileState") == "ACTIVE":
        print(p["id"])
PY
)
rm -f "$RESPFILE"

# The list does not carry each profile's certificates, so every candidate is
# asked for its own: a profile made against a different certificate cannot
# sign this build, and choosing one on its name alone is how a run tried to
# create a second profile with a name Apple already had twice.
PID=""
for candidate in $CANDS; do
  api GET "$API/profiles/$candidate/relationships/certificates"
  if [ "$STATUS" = "200" ] && printf '%s' "$RESP" | grep -q "\"$CERT\""; then
    PID=$candidate
    break
  fi
done

# ---- one write at most, and only what is absent --------------------------
if [ -n "$PID" ]; then
  api GET "$API/profiles/$PID"
  BODY=$RESP
  [ "$STATUS" = "200" ] || fallback "downloading the existing profile failed (HTTP $STATUS): $(body_error "$BODY")"
  PNAME=$(printf '%s' "$BODY" | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["attributes"]["name"])')
  say "reusing the existing App Store profile \"$PNAME\" ($PID), which already carries this certificate"
  SOURCE=reused
else
  if [ -z "$BID" ]; then
    api POST -H 'Content-Type: application/json' \
      -d "{\"data\":{\"type\":\"bundleIds\",\"attributes\":{\"identifier\":\"$BUNDLE\",\"name\":\"Marketak Notification Service\",\"platform\":\"IOS\"}}}" \
      "$API/bundleIds"
    BODY=$RESP
    case "$STATUS" in
      201) BID=$(printf '%s' "$BODY" | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"]["id"])'); say "registered bundle id $BUNDLE ($BID)" ;;
      409) api GET "$API/bundleIds?filter%5Bidentifier%5D=$BUNDLE&limit=1"; BID=$(printf '%s' "$RESP" | python3 -c 'import json,sys; print(json.load(sys.stdin)["data"][0]["id"])'); say "bundle id $BUNDLE already registered ($BID)" ;;
      401|403) fallback "the App Store Connect key can read the account but cannot register a bundle id (HTTP $STATUS). Apple said: $(body_error "$BODY")" ;;
      *) fallback "registering the bundle id failed (HTTP $STATUS): $(body_error "$BODY")" ;;
    esac
  fi
  # Apple refuses a create when two profiles already carry the name, so a
  # refusal is answered once with a name that cannot collide.
  PNAME="$BUNDLE App Store"
  api POST -H 'Content-Type: application/json' \
    -d "{\"data\":{\"type\":\"profiles\",\"attributes\":{\"name\":\"$PNAME\",\"profileType\":\"IOS_APP_STORE\"},\"relationships\":{\"bundleId\":{\"data\":{\"type\":\"bundleIds\",\"id\":\"$BID\"}},\"certificates\":{\"data\":[{\"type\":\"certificates\",\"id\":\"$CERT\"}]}}}}" \
    "$API/profiles"
  BODY=$RESP
  if [ "$STATUS" = "409" ]; then
    say "Apple refused the name \"$PNAME\" ($(body_error "$BODY")); trying one that cannot collide"
    PNAME="$BUNDLE App Store $(printf '%s' "$CERT" | cut -c1-6)"
    api POST -H 'Content-Type: application/json' \
      -d "{\"data\":{\"type\":\"profiles\",\"attributes\":{\"name\":\"$PNAME\",\"profileType\":\"IOS_APP_STORE\"},\"relationships\":{\"bundleId\":{\"data\":{\"type\":\"bundleIds\",\"id\":\"$BID\"}},\"certificates\":{\"data\":[{\"type\":\"certificates\",\"id\":\"$CERT\"}]}}}}" \
      "$API/profiles"
    BODY=$RESP
  fi
  case "$STATUS" in
    201) ;;
    401|403) fallback "the App Store Connect key can read the account but cannot create a provisioning profile (HTTP $STATUS). Apple said: $(body_error "$BODY")" ;;
    *) fallback "creating the extension's profile failed (HTTP $STATUS): $(body_error "$BODY")" ;;
  esac
  SOURCE=created
fi

printf '%s' "$BODY" | python3 -c 'import base64,json,sys; open(sys.argv[1],"wb").write(base64.b64decode(json.load(sys.stdin)["data"]["attributes"]["profileContent"]))' "$PROFILES_DIR/extension.mobileprovision"
say "extension profile: $PNAME ($SOURCE from the API), written to $PROFILES_DIR/extension.mobileprovision"
echo "name=$PNAME"
echo "source=api"
