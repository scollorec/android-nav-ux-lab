#!/usr/bin/env bash
set -Eeuo pipefail

: "${EXPECTED_PACKAGE:?EXPECTED_PACKAGE is required}"
: "${SCREENSHOT_PYTHON:?SCREENSHOT_PYTHON is required}"

ANDROID_SERIAL="${ANDROID_SERIAL:-emulator-${EMULATOR_PORT:-5554}}"
ADB_BIN="${ADB_BIN:-adb}"
EVIDENCE_DIR="${EVIDENCE_DIR:-evidence}"
PARK_MAP_READY_SECONDS="${PARK_MAP_READY_SECONDS:-10}"
PARK_TILE_SETTLE_SECONDS="${PARK_TILE_SETTLE_SECONDS:-12}"
PARK_DOUBLE_TAPS="${PARK_DOUBLE_TAPS:-9}"
LAB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CHECKER="${PARK_FILL_CHECKER:-$LAB_ROOT/scripts/check-park-fill.py}"

mkdir -p "$EVIDENCE_DIR/screenshots" "$EVIDENCE_DIR/diagnostics"
SCREENSHOT="$EVIDENCE_DIR/screenshots/park-neighbourhood.png"
CHECK_JSON="$EVIDENCE_DIR/diagnostics/park-fill-check.json"
: > "$EVIDENCE_DIR/junit-park-cases.xml"
checks=0
failures=0

adb_cmd() { "$ADB_BIN" -s "$ANDROID_SERIAL" "$@"; }

record_check() {
  local name="$1" passed="$2"
  checks=$((checks + 1))
  if [[ "$passed" == "true" ]]; then
    printf '  <testcase classname="android.nav.park" name="%s"/>\n' "$name" >> "$EVIDENCE_DIR/junit-park-cases.xml"
  else
    failures=$((failures + 1))
    printf '  <testcase classname="android.nav.park" name="%s"><failure message="Assertion failed: %s"/></testcase>\n' "$name" "$name" >> "$EVIDENCE_DIR/junit-park-cases.xml"
  fi
}

finish_park_test() {
  local rc=$?
  trap - EXIT
  {
    printf '<testsuite name="android-nav-park-fill" tests="%s" failures="%s" errors="0" skipped="0">\n' "$checks" "$failures"
    cat "$EVIDENCE_DIR/junit-park-cases.xml"
    printf '</testsuite>\n'
  } > "$EVIDENCE_DIR/junit-park.xml"
  if [[ "$rc" -ne 0 || "$failures" -ne 0 ]]; then
    echo "::error::Park-fill visual check failed (script_exit=$rc, assertion_failures=$failures)."
    exit 1
  fi
  echo "Neighbourhood screenshot confirms the approved dark-green park fill."
}
trap finish_park_test EXIT

# Reset the map to the app's deterministic default camera. The GPS scenario
# runs first and may pan or leave the map at a non-neighbourhood zoom.
adb_cmd shell am force-stop "$EXPECTED_PACKAGE" > "$EVIDENCE_DIR/diagnostics/park-app-force-stop.txt" 2>&1
adb_cmd shell monkey -p "$EXPECTED_PACKAGE" -c android.intent.category.LAUNCHER 1 > "$EVIDENCE_DIR/diagnostics/park-app-launch.txt" 2>&1
sleep "$PARK_MAP_READY_SECONDS"

# The default camera is 54.5,-3 at zoom 5. Pan by the Mercator screen offset
# from that camera to Hyde Park, London (51.5073,-0.1657), then double-tap
# around the target point to reach neighbourhood scale without GPS callbacks.
adb_cmd shell input swipe 650 1230 585 1117 650 > "$EVIDENCE_DIR/diagnostics/park-pan-to-london.txt" 2>&1
sleep 1
for _ in $(seq 1 "$PARK_DOUBLE_TAPS"); do
  adb_cmd shell input tap 540 1170 >> "$EVIDENCE_DIR/diagnostics/park-zoom-gestures.txt" 2>&1
  adb_cmd shell input tap 540 1170 >> "$EVIDENCE_DIR/diagnostics/park-zoom-gestures.txt" 2>&1
  sleep 0.45
done
sleep "$PARK_TILE_SETTLE_SECONDS"

adb_cmd exec-out screencap -p > "$SCREENSHOT" 2> "$EVIDENCE_DIR/diagnostics/park-screenshot-capture.txt"
if [[ -s "$SCREENSHOT" ]] && "$SCREENSHOT_PYTHON" "$CHECKER" "$SCREENSHOT" > "$CHECK_JSON" 2>&1; then
  record_check "neighbourhood_map_contains_approved_dark_green_park_fill" true
else
  record_check "neighbourhood_map_contains_approved_dark_green_park_fill" false
fi

if [[ -s "$SCREENSHOT" ]]; then
  record_check "neighbourhood_screenshot_captured" true
else
  record_check "neighbourhood_screenshot_captured" false
fi
