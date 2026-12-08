#!/usr/bin/env bash
# Continuous integration gate: static analysis, tests, release build.
#
# Wave gates run this on the wave branch before merge, and F1 runs it on the
# integration branch. Fails fast so the first red signal is the one reported.

set -euo pipefail

BOLD=$'\033[1m'
RED=$'\033[31m'
GREEN=$'\033[32m'
YELLOW=$'\033[33m'
RESET=$'\033[0m'

SKIP_BUILD=0
SKIP_FIXTURES=0

for argument in "$@"; do
  case "$argument" in
    --skip-build) SKIP_BUILD=1 ;;
    --skip-fixtures) SKIP_FIXTURES=1 ;;
    --help)
      cat <<'USAGE'
ci.sh - analyze, test and build the project

Usage:
  bash tool/ci.sh [--skip-build] [--skip-fixtures]

Options:
  --skip-build      omit `flutter build linux --release` (fast local loop)
  --skip-fixtures   omit the fixture determinism check
  --help            print this message
USAGE
      exit 0
      ;;
    *)
      printf '%sunknown option: %s%s\n' "$RED" "$argument" "$RESET" >&2
      exit 2
      ;;
  esac
done

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

step() {
  printf '\n%s=== %s ===%s\n' "$BOLD" "$1" "$RESET"
}

fail() {
  printf '\n%sCI FAIL: %s%s\n' "$RED" "$1" "$RESET" >&2
  exit 1
}

step 'flutter analyze'
flutter analyze --fatal-infos || fail 'analyze reported issues'

step 'flutter test'
flutter test || fail 'tests failed'

if [[ "$SKIP_FIXTURES" -eq 0 ]]; then
  step 'fixture determinism'
  if ! python3 -c 'import pptx' 2>/dev/null; then
    printf '%sskipped: python-pptx not installed (pip install -r tool/requirements.txt)%s\n' \
      "$YELLOW" "$RESET"
  else
    first_pass="$(mktemp)"
    second_pass="$(mktemp)"
    trap 'rm -f "$first_pass" "$second_pass"' EXIT
    python3 tool/make_fixtures.py >/dev/null
    sha256sum test/fixtures/pptx/*.pptx | sort >"$first_pass"
    python3 tool/make_fixtures.py >/dev/null
    sha256sum test/fixtures/pptx/*.pptx | sort >"$second_pass"
    diff -q "$first_pass" "$second_pass" >/dev/null \
      || fail 'fixture regeneration is not deterministic'
    fixture_count="$(wc -l <"$first_pass" | tr -d ' ')"
    printf '%s%s fixtures byte-identical across two runs%s\n' \
      "$GREEN" "$fixture_count" "$RESET"
  fi
fi

if [[ "$SKIP_BUILD" -eq 0 ]]; then
  step 'flutter build linux --release'
  flutter build linux --release || fail 'release build failed'
fi

printf '\n%sCI PASS%s\n' "$GREEN" "$RESET"
