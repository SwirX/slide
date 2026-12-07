#!/usr/bin/env bash
# Publish a recorded release to the hyperion store.
#
# Manual-run only: this script is never invoked by CI or by tool/release.dart.
# It reads releases/releases.json, prints exactly what it would POST, and does
# nothing further unless --yes is passed.
#
# Requires:
#   HYPERION_ADMIN_TOKEN   admin bearer token
#   HYPERION_API           optional; defaults to https://hyperion.alibks.dev/api/v1

set -euo pipefail

BOLD=$'\033[1m'
RED=$'\033[31m'
GREEN=$'\033[32m'
YELLOW=$'\033[33m'
RESET=$'\033[0m'

API_BASE="${HYPERION_API:-https://hyperion.alibks.dev/api/v1}"
APP_ID="slide"
CONFIRMED=0
TARGET_VERSION=""
CREATE_APP=0

usage() {
  cat <<'USAGE'
push-hyperion.sh - publish a recorded release to the hyperion store

Usage:
  scripts/push-hyperion.sh [--version X.Y.Z] [--create-app] [--yes]

Options:
  --version X.Y.Z   release to publish; defaults to the newest in the manifest
  --create-app      also POST /apps to register the app before publishing
  --yes             actually perform the requests; without it, plan only
  --help            print this message

Environment:
  HYPERION_ADMIN_TOKEN   required for --yes
  HYPERION_API           override the API base URL

The script refuses to run when `dart run tool/release.dart verify
--hyperion-lint` does not pass, so a manifest that hyperion would reject never
reaches the network.
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --version) TARGET_VERSION="${2:?--version requires a value}"; shift 2 ;;
    --create-app) CREATE_APP=1; shift ;;
    --yes) CONFIRMED=1; shift ;;
    --help) usage; exit 0 ;;
    *) printf '%sunknown option: %s%s\n' "$RED" "$1" "$RESET" >&2; exit 2 ;;
  esac
done

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

MANIFEST="releases/releases.json"
if [[ ! -f "$MANIFEST" ]]; then
  printf '%sno manifest at %s; run tool/release.dart cut first%s\n' \
    "$RED" "$MANIFEST" "$RESET" >&2
  exit 2
fi

printf '%s=== verifying manifest ===%s\n' "$BOLD" "$RESET"
if ! dart run tool/release.dart verify --hyperion-lint; then
  printf '%sverification failed; refusing to publish%s\n' "$RED" "$RESET" >&2
  exit 2
fi

read_release() {
  python3 - "$MANIFEST" "$TARGET_VERSION" <<'PY'
import json
import sys

manifest_path, requested = sys.argv[1], sys.argv[2]
with open(manifest_path) as handle:
    document = json.load(handle)

releases = document.get("releases", [])
if not releases:
    sys.exit("manifest has no releases")

if requested:
    matches = [r for r in releases if r["version"] == requested]
    if not matches:
        sys.exit(f"no release recorded for version {requested}")
    release = matches[-1]
else:
    release = releases[-1]

download = release["downloads"][0]
fields = [
    release["version"],
    release["platform"],
    release["release_date"],
    download["label"],
    download["path"],
    str(download["size_bytes"]),
    download["checksum_sha256"],
    str(len(release["changelog"])),
]
print("\t".join(fields))
PY
}

IFS=$'\t' read -r VERSION PLATFORM RELEASE_DATE LABEL ARTIFACT_PATH SIZE_BYTES CHECKSUM CHANGE_COUNT < <(read_release)

ARTIFACT_NAME="$(basename "$ARTIFACT_PATH")"

printf '\n%s=== publish plan ===%s\n' "$BOLD" "$RESET"
printf 'api            %s\n' "$API_BASE"
printf 'app_id         %s\n' "$APP_ID"
printf 'version        %s\n' "$VERSION"
printf 'platform       %s\n' "$PLATFORM"
printf 'release_date   %s\n' "$RELEASE_DATE"
printf 'artifact       %s (%s bytes)\n' "$ARTIFACT_PATH" "$SIZE_BYTES"
printf 'label          %s\n' "$LABEL"
printf 'sha256         %s\n' "$CHECKSUM"
printf 'changelog      %s entries\n' "$CHANGE_COUNT"
printf '\nrequests:\n'
if [[ "$CREATE_APP" -eq 1 ]]; then
  printf '  1. POST %s/apps\n' "$API_BASE"
  printf '  2. POST %s/upload?bucket=artifacts&filename=%s\n' "$API_BASE" "$ARTIFACT_NAME"
  printf '  3. POST %s/apps/%s/releases\n' "$API_BASE" "$APP_ID"
else
  printf '  1. POST %s/upload?bucket=artifacts&filename=%s\n' "$API_BASE" "$ARTIFACT_NAME"
  printf '  2. POST %s/apps/%s/releases\n' "$API_BASE" "$APP_ID"
fi

if [[ "$CONFIRMED" -ne 1 ]]; then
  printf '\n%splan only; pass --yes to execute%s\n' "$YELLOW" "$RESET"
  exit 0
fi

if [[ -z "${HYPERION_ADMIN_TOKEN:-}" ]]; then
  printf '\n%sHYPERION_ADMIN_TOKEN is not set%s\n' "$RED" "$RESET" >&2
  exit 2
fi

if ! command -v curl >/dev/null 2>&1; then
  printf '%scurl is required to publish%s\n' "$RED" "$RESET" >&2
  exit 2
fi

if [[ "$CREATE_APP" -eq 1 ]]; then
  printf '\n%s=== POST /apps ===%s\n' "$BOLD" "$RESET"
  app_payload="$(python3 - <<'PY'
import json

print(json.dumps({
    "id": "slide",
    "name": "Slide",
    "author": "SwirX",
    "category": "productivity",
    "status": "beta",
    "license": "proprietary",
    "short_description": "A presentation editor with keyframe animations, morph transitions and a portable .sldeck format.",
    "full_description": (
        "Slide is a desktop presentation editor built from scratch in Flutter. "
        "It edits decks in a portable .sldeck bundle, animates elements with a "
        "keyframe timeline, morphs shapes between slides, and imports PDFs into "
        "editable text, shapes and images. PowerPoint import and export are in "
        "development."
    ),
    "platforms": ["linux"],
    "tags": ["presentation", "editor", "animation"],
}))
PY
)"
  curl --fail-with-body --silent --show-error \
    -X POST "$API_BASE/apps" \
    -H "Authorization: Bearer $HYPERION_ADMIN_TOKEN" \
    -H 'Content-Type: application/json' \
    --data "$app_payload"
  printf '\n'
fi

printf '\n%s=== uploading artifact ===%s\n' "$BOLD" "$RESET"
upload_response="$(
  curl --fail-with-body --silent --show-error \
    -X POST "$API_BASE/upload?bucket=artifacts&filename=$ARTIFACT_NAME" \
    -H "Authorization: Bearer $HYPERION_ADMIN_TOKEN" \
    -H 'Content-Type: application/gzip' \
    --data-binary "@$ARTIFACT_PATH"
)"
printf '%s\n' "$upload_response"

DOWNLOAD_URL="$(printf '%s' "$upload_response" | python3 -c 'import json,sys; print(json.load(sys.stdin)["download_url"])')"

printf '\n%s=== publishing release ===%s\n' "$BOLD" "$RESET"
release_payload="$(
  python3 - "$MANIFEST" "$VERSION" "$DOWNLOAD_URL" <<'PY'
import json
import sys

manifest_path, version, download_url = sys.argv[1], sys.argv[2], sys.argv[3]
with open(manifest_path) as handle:
    document = json.load(handle)

release = [r for r in document["releases"] if r["version"] == version][-1]
download = dict(release["downloads"][0])
# hyperion stores the uploaded URL; `path` is local bookkeeping only.
download.pop("path", None)
download["url"] = download_url

print(json.dumps({
    "app_id": release["app_id"],
    "platform": release["platform"],
    "version": release["version"],
    "release_date": release["release_date"],
    "min_sdk": release["min_sdk"],
    "min_os": release["min_os"],
    "changelog": release["changelog"],
    "downloads": [download],
}))
PY
)"
curl --fail-with-body --silent --show-error \
  -X POST "$API_BASE/apps/$APP_ID/releases" \
  -H "Authorization: Bearer $HYPERION_ADMIN_TOKEN" \
  -H 'Content-Type: application/json' \
  --data "$release_payload"

printf '\n%spublished %s/%s%s\n' "$GREEN" "$PLATFORM" "$VERSION" "$RESET"
