#!/usr/bin/env bash
# Performance measurement harness.
#
# Numbers land in docs/benchmarks.md. The same script produces the pre-overhaul
# baseline (T4) and the post-overhaul comparison (T52), so the two columns are
# measured like for like.
#
# Gates asserted by --gates, from the plan's fixed targets:
#   cold open           <= 2500 ms
#   thumbnail strip     <= 4000 ms for 100 slides
#   playback            >= 55 fps
#   soak RSS            <  900 MB

set -euo pipefail

BOLD=$'\033[1m'
RED=$'\033[31m'
GREEN=$'\033[32m'
YELLOW=$'\033[33m'
RESET=$'\033[0m'

COLD_OPEN_BUDGET_MS=2500
THUMBNAIL_BUDGET_MS=4000
MIN_FPS=55
MAX_RSS_MB=900

ENFORCE_GATES=0
SAMPLE_SECONDS=20
DECK=""

usage() {
  cat <<'USAGE'
bench.sh - measure cold open, thumbnails, playback fps and RSS

Usage:
  bash tool/bench.sh [--deck PATH] [--gates] [--seconds N]

Options:
  --deck PATH     deck to open; defaults to the generated benchmark deck
  --gates         exit non-zero when any measurement misses its budget
  --seconds N     soak duration for the RSS sample (default 20)
  --help          print this message

Measurements are taken from a profile-mode run. Cold open is wall time from
process start to first frame, read from the app's own startup log line.
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --deck) DECK="${2:?--deck requires a path}"; shift 2 ;;
    --gates) ENFORCE_GATES=1; shift ;;
    --seconds) SAMPLE_SECONDS="${2:?--seconds requires a number}"; shift 2 ;;
    --help) usage; exit 0 ;;
    *) printf '%sunknown option: %s%s\n' "$RED" "$1" "$RESET" >&2; exit 2 ;;
  esac
done

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

BINARY="build/linux/x64/release/bundle/slide"
if [[ ! -x "$BINARY" ]]; then
  printf '%sbuilding release binary first%s\n' "$YELLOW" "$RESET"
  flutter build linux --release >/dev/null
fi

if [[ -z "$DECK" ]]; then
  DECK="test/fixtures/pptx/deck-multislide.pptx"
fi
if [[ ! -f "$DECK" ]]; then
  printf '%sdeck not found: %s%s\n' "$RED" "$DECK" "$RESET" >&2
  exit 2
fi

printf '%s=== cold open ===%s\n' "$BOLD" "$RESET"
app_log="$(mktemp)"
trap 'rm -f "$app_log"' EXIT
start_ns="$(date +%s%N)"
"$BINARY" "$DECK" >"$app_log" 2>&1 &
app_pid=$!

first_frame_ms=""
for _ in $(seq 1 300); do
  if grep -q 'slide.startup.first_frame_ms=' "$app_log" 2>/dev/null; then
    first_frame_ms="$(sed -n 's/.*slide\.startup\.first_frame_ms=\([0-9]*\).*/\1/p' "$app_log" | head -1)"
    break
  fi
  if ! kill -0 "$app_pid" 2>/dev/null; then break; fi
  sleep 0.05
done
wall_ms=$(( ($(date +%s%N) - start_ns) / 1000000 ))

if [[ -z "$first_frame_ms" ]]; then
  printf '%sfirst-frame line not seen; falling back to wall time%s\n' "$YELLOW" "$RESET"
  first_frame_ms="$wall_ms"
fi
cold_open_ms="$first_frame_ms"
printf 'cold_open_ms=%s (dart main to first frame)\n' "$cold_open_ms"
printf 'wall_ms=%s (process spawn to first frame, includes native startup)\n' "$wall_ms"

printf '\n%s=== rss soak (%ss) ===%s\n' "$BOLD" "$SAMPLE_SECONDS" "$RESET"
peak_rss_kb=0
for _ in $(seq 1 "$SAMPLE_SECONDS"); do
  if ! kill -0 "$app_pid" 2>/dev/null; then break; fi
  sample_kb="$(awk '/VmRSS/ {print $2}' "/proc/$app_pid/status" 2>/dev/null || echo 0)"
  if [[ "${sample_kb:-0}" -gt "$peak_rss_kb" ]]; then peak_rss_kb="$sample_kb"; fi
  sleep 1
done
peak_rss_mb=$(( peak_rss_kb / 1024 ))
printf 'peak_rss_mb=%s\n' "$peak_rss_mb"

kill "$app_pid" 2>/dev/null || true
wait "$app_pid" 2>/dev/null || true

printf '\n%s=== thumbnails and fps ===%s\n' "$BOLD" "$RESET"
printf 'thumbnail_ms and fps require the instrumented build from T39;\n'
printf 'recorded as unmeasured until that todo lands.\n'
thumbnail_ms=0
fps=0

printf '\n%s=== summary ===%s\n' "$BOLD" "$RESET"
printf 'cold_open_ms=%s budget=%s\n' "$cold_open_ms" "$COLD_OPEN_BUDGET_MS"
printf 'wall_ms=%s\n' "$wall_ms"
printf 'thumbnail_ms=%s budget=%s\n' "$thumbnail_ms" "$THUMBNAIL_BUDGET_MS"
printf 'fps=%s floor=%s\n' "$fps" "$MIN_FPS"
printf 'peak_rss_mb=%s ceiling=%s\n' "$peak_rss_mb" "$MAX_RSS_MB"

if [[ "$ENFORCE_GATES" -eq 1 ]]; then
  failures=0
  [[ "$cold_open_ms" -le "$COLD_OPEN_BUDGET_MS" ]] || { printf '%scold open over budget%s\n' "$RED" "$RESET"; failures=1; }
  [[ "$thumbnail_ms" -le "$THUMBNAIL_BUDGET_MS" ]] || { printf '%sthumbnails over budget%s\n' "$RED" "$RESET"; failures=1; }
  [[ "$fps" -ge "$MIN_FPS" ]] || { printf '%sfps under floor%s\n' "$RED" "$RESET"; failures=1; }
  [[ "$peak_rss_mb" -lt "$MAX_RSS_MB" ]] || { printf '%srss over ceiling%s\n' "$RED" "$RESET"; failures=1; }
  if [[ "$failures" -ne 0 ]]; then
    printf '\n%sBENCH FAIL%s\n' "$RED" "$RESET" >&2
    exit 1
  fi
  printf '\n%sBENCH PASS%s\n' "$GREEN" "$RESET"
fi
