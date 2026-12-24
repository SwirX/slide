#!/usr/bin/env bash
# Prove the branding step replaced every stock Flutter template icon.
#
# tool/stock_icon_hashes.txt was captured before any icon was regenerated. A
# file whose sha256 still matches its captured value was never touched, which is
# a branding gap rather than a passing check.

set -euo pipefail

RED=$'\033[31m'
GREEN=$'\033[32m'
YELLOW=$'\033[33m'
BOLD=$'\033[1m'
RESET=$'\033[0m'

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

STOCK_HASHES="tool/stock_icon_hashes.txt"
RECAPTURE=0

usage() {
  cat <<'USAGE'
check-icons.sh - assert every stock template icon was replaced

Usage:
  bash tool/check-icons.sh [--recapture]

Options:
  --recapture   overwrite tool/stock_icon_hashes.txt with current hashes.
                Only correct on a tree that still has the stock icons.
  --help        print this message

Exit codes:
  0  every recorded icon differs from its stock hash
  1  at least one icon is still stock, or a recorded file is missing
  2  the hash record is absent
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --recapture) RECAPTURE=1; shift ;;
    --help) usage; exit 0 ;;
    *) printf '%sunknown option: %s%s\n' "$RED" "$1" "$RESET" >&2; exit 2 ;;
  esac
done

collect_icon_paths() {
  find android/app/src/main/res -name 'ic_launcher*.png' -o -name 'ic_launcher*.xml' 2>/dev/null | sort
  find ios/Runner/Assets.xcassets/AppIcon.appiconset -name '*.png' 2>/dev/null | sort
  find macos/Runner/Assets.xcassets/AppIcon.appiconset -name '*.png' 2>/dev/null | sort
  ls windows/runner/resources/app_icon.ico 2>/dev/null || true
  ls web/favicon.png 2>/dev/null || true
  find web/icons -name '*.png' 2>/dev/null | sort
}

if [[ "$RECAPTURE" -eq 1 ]]; then
  {
    printf '# Stock Flutter template icon hashes, captured before branding replaced them.\n'
    printf '# tool/check-icons.sh replays this capture; any file whose sha256 still matches\n'
    printf '# is proof the branding step did not reach it.\n'
    printf '# Captured: %s\n\n' "$(date -Iseconds)"
    collect_icon_paths | xargs -r sha256sum
  } >"$STOCK_HASHES"
  printf '%srecaptured %s%s\n' "$YELLOW" "$STOCK_HASHES" "$RESET"
  exit 0
fi

if [[ ! -f "$STOCK_HASHES" ]]; then
  printf '%sno hash record at %s; run --recapture on a stock tree%s\n' \
    "$RED" "$STOCK_HASHES" "$RESET" >&2
  exit 2
fi

printf '%s=== icon replacement audit ===%s\n' "$BOLD" "$RESET"

still_stock=0
missing=0
replaced=0

while read -r recorded_hash path; do
  [[ -z "${path:-}" ]] && continue
  case "$recorded_hash" in \#*) continue ;; esac

  if [[ ! -f "$path" ]]; then
    printf '%smissing   %s%s\n' "$RED" "$path" "$RESET"
    missing=$((missing + 1))
    continue
  fi

  current_hash="$(sha256sum "$path" | cut -d' ' -f1)"
  if [[ "$current_hash" == "$recorded_hash" ]]; then
    printf '%sstock     %s%s\n' "$RED" "$path" "$RESET"
    still_stock=$((still_stock + 1))
  else
    replaced=$((replaced + 1))
  fi
done <"$STOCK_HASHES"

printf '\nreplaced %s, still stock %s, missing %s\n' \
  "$replaced" "$still_stock" "$missing"

# Files added after the capture (adaptive layers, extra iOS sizes) are branding
# output by definition, so they are reported but never a failure.
recorded_count="$(grep -cv '^#\|^$' "$STOCK_HASHES")"
present_count="$(collect_icon_paths | wc -l | tr -d ' ')"
if [[ "$present_count" -gt "$recorded_count" ]]; then
  printf '%s%s icon files added since the capture%s\n' \
    "$YELLOW" "$((present_count - recorded_count))" "$RESET"
fi

if [[ "$still_stock" -gt 0 || "$missing" -gt 0 ]]; then
  printf '\n%sICON CHECK FAILED%s\n' "$RED" "$RESET" >&2
  exit 1
fi

printf '\n%sICON CHECK PASS%s\n' "$GREEN" "$RESET"
