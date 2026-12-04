#!/usr/bin/env bash
# Fail if a secret-looking value is committed (task 0.30). .env.example holds
# names only; real values never enter the repo.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
ENV_FILES="$(git ls-files | grep -E '^\.env' | grep -v '^\.env\.example$' || true)"
if [ -n "$ENV_FILES" ]; then
  echo "FAIL: an .env file is committed: $ENV_FILES"
  exit 1
fi
KEY_FILES="$(git ls-files | grep -E '(\.jks|\.keystore|\.p12|\.pfx)$|(^|/)key\.properties$' || true)"
if [ -n "$KEY_FILES" ]; then
  echo "FAIL: a signing key or keystore is committed: $KEY_FILES"
  exit 1
fi
PATTERN='-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----|service_role.{0,30}eyJ|eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9\.[A-Za-z0-9_-]{10,}'
if git grep -nE -e "$PATTERN" -- . ':(exclude)tools/check_secrets.sh' > /tmp/secret_hits.txt 2>/dev/null; then
  head -5 /tmp/secret_hits.txt
  echo "FAIL: secret-looking value found"
  exit 1
fi
echo "secrets check OK"
