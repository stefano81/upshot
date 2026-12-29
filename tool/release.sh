#!/usr/bin/env bash
#
# Build a signed Android App Bundle:
#
#     tool/release.sh [vX.Y.Z]
#
# With no argument the current source is built with HEAD's development
# identity: the nearest tag plus its distance, and HEAD's commit count.
# An explicit tag keeps that release's identity. The build identity
# comes from tool/version.sh, the same derivation CI uses. Secrets are
# read from the environment, or from the gitignored .env at the
# repository root when present:
#
#   KEYSTORE_PASSWORD  the upload keystore's password
#   KEY_PASSWORD       the upload key's password
#   APP_TOKEN          the collection service's app token
#
# UPSHOT_KEYSTORE_FILE may point at a keystore outside the checkout;
# it defaults to upshot-upload.jks at the repository root.

set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." >/dev/null 2>&1 && pwd)
cd "$repo_root"

if [[ -f .env ]]; then
  # shellcheck source=/dev/null
  source .env
fi

: "${KEYSTORE_PASSWORD:?set KEYSTORE_PASSWORD in .env or the environment}"
: "${KEY_PASSWORD:?set KEY_PASSWORD in .env or the environment}"
: "${APP_TOKEN:?set APP_TOKEN in .env or the environment}"

# No argument selects HEAD (a development build); an explicit tag
# names that release exactly.
#
# `source <(...)` silently yields nothing under macOS's Bash 3.2;
# capture first, then source via stdin (and propagate failures).
version_env=$(tool/version.sh "${1:-HEAD}")
# shellcheck source=/dev/null
source /dev/stdin <<<"$version_env"

echo "release.sh: building $BUILD_NAME ($BUILD_NUMBER)"

keystore=${UPSHOT_KEYSTORE_FILE:-$repo_root/upshot-upload.jks}
if [[ ! -f "$keystore" ]]; then
  echo "release.sh: keystore not found: $keystore" >&2
  echo "Set UPSHOT_KEYSTORE_FILE to its path." >&2
  exit 1
fi

UPSHOT_KEYSTORE_FILE="$keystore" \
UPSHOT_KEYSTORE_PASSWORD="$KEYSTORE_PASSWORD" \
UPSHOT_KEY_ALIAS=upshot \
UPSHOT_KEY_PASSWORD="$KEY_PASSWORD" \
  flutter build appbundle --release \
    --build-name="$BUILD_NAME" \
    --build-number="$BUILD_NUMBER" \
    --dart-define=UPSHOT_APP_TOKEN="$APP_TOKEN"
