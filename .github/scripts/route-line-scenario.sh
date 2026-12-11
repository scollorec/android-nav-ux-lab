#!/usr/bin/env bash
set -Eeuo pipefail

: "${EXPECTED_PACKAGE:?EXPECTED_PACKAGE is required}"
: "${SCREENSHOT_PYTHON:?SCREENSHOT_PYTHON is required}"

ANDROID_SERIAL="${ANDROID_SERIAL:-emulator-${EMULATOR_PORT:-5554}}"
ADB_BIN="${ADB_BIN:-adb}"
EVIDENCE_DIR="${EVIDENCE_DIR:-evidence}"
ROUTE_READY_TIMEOUT_SECONDS="${ROUTE_LINE_READY_TIMEOUT_SECONDS:-60}"
ROUTE_FIX_LONGITUDE="${ROUTE_LINE_FIX_LONGITUDE:-2.3376}"
ROUTE_FIX_LATITUDE="${ROUTE_LINE_FIX_LATITUDE:-48.8606}"
ROUTE_DEST_TAP_X="${ROUTE_LINE_DEST_TAP_X:-800}"
ROUTE_DEST_TAP_Y="${ROUTE_LINE_DEST_TAP_Y:-1200}"
LAB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CHECKER="${ROUTE_LINE_CHECKER:-$LAB_ROOT/scripts/check-route-gradient.py}"

mkdir -p "$EVIDENCE_DIR/screenshots" "$EVIDENCE_DIR/diagnostics"
SCREENSHOT="$EVIDENCE_DIR/screenshots/route-gradient.png"
UI_XML="$EVIDENCE_DIR/diagnostics/route-gradient-window.xml"
CHECK_JSON="$EVIDENCE_DIR/diagnostics/route-gradient-check.json"
: > "$EVIDENCE_DIR/junit-route-line-cases.xml"
checks=0
failures=0

adb_cmd() { "$ADB_BIN" -s "$ANDROID_SERIAL" "$@"; }

record_check() {
  local name="$1" passed="$2"
  checks=$((checks + 1))
  if [[ "$passed" == "true" ]]; then
    printf '  <testcase classname="android.nav.route_line" name="%s"/>\n' "$name" >> "$EVIDENCE_DIR/junit-route-line-cases.xml"
  else
    failures=$((failures + 1))
    printf '  <testcase classname="android.nav.route_line" name="%s"><failure message="Assertion failed: %s"/></testcase>\n' "$name" "$name" >> "$EVIDENCE_DIR/junit-route-line-cases.xml"
  fi
}

finish_route_test() {
  local rc=$?
  trap - EXIT
  adb_cmd logcat -d -t 6000 -b all > "$EVIDENCE_DIR/diagnostics/route-gradient-logcat.txt" 2>&1 || true
  {
    printf '<testsuite name="android-nav-stitch-route-gradient" tests="%s" failures="%s" errors="0" skipped="0">\n' "$checks" "$failures"
    cat "$EVIDENCE_DIR/junit-route-line-cases.xml"
    printf '</testsuite>\n'
  } > "$EVIDENCE_DIR/junit-route-line.xml"
  if [[ "$rc" -ne 0 || "$failures" -ne 0 ]]; then
    echo "::error::Stitch route-gradient visual test failed (script_exit=$rc, assertion_failures=$failures)."
    exit 1
  fi
  echo "Active route screenshot contains the Stitch blue-to-periwinkle gradient."
}
trap finish_route_test EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

# Restart from a clean map state and put the synthetic GPS origin in central Paris.
adb_cmd shell am force-stop "$EXPECTED_PACKAGE" > "$EVIDENCE_DIR/diagnostics/route-app-force-stop.txt" 2>&1
adb_cmd emu geo fix "$ROUTE_FIX_LONGITUDE" "$ROUTE_FIX_LATITUDE" 35 8 0 > "$EVIDENCE_DIR/diagnostics/route-origin-fix.txt" 2>&1
adb_cmd shell monkey -p "$EXPECTED_PACKAGE" -c android.intent.category.LAUNCHER 1 > "$EVIDENCE_DIR/diagnostics/route-app-launch.txt" 2>&1
sleep 8

# Tapping the live map sets a real map-coordinate destination and exercises the
# same route repository and GeoJSON source as the production flow.
adb_cmd shell input tap "$ROUTE_DEST_TAP_X" "$ROUTE_DEST_TAP_Y" > "$EVIDENCE_DIR/diagnostics/route-destination-tap.txt" 2>&1

route_ready=false
deadline=$((SECONDS + ROUTE_READY_TIMEOUT_SECONDS))
while (( SECONDS < deadline )); do
  adb_cmd shell uiautomator dump /sdcard/route-gradient-window.xml > "$EVIDENCE_DIR/diagnostics/route-gradient-uiautomator-dump.txt" 2>&1 || true
  adb_cmd pull /sdcard/route-gradient-window.xml "$UI_XML" >> "$EVIDENCE_DIR/diagnostics/route-gradient-uiautomator-dump.txt" 2>&1 || true
  if grep -Fq "NOT TURN-BY-TURN" "$UI_XML" 2>/dev/null; then
    route_ready=true
    break
  fi
  sleep 2
done

if grep -Fq "package=\"$EXPECTED_PACKAGE\"" "$UI_XML" 2>/dev/null; then
  record_check "route_screen_belongs_to_production_app" true
else
  record_check "route_screen_belongs_to_production_app" false
fi

if [[ "$route_ready" == "true" ]]; then
  record_check "real_route_preview_completed" true
else
  record_check "real_route_preview_completed" false
fi

adb_cmd exec-out screencap -p > "$SCREENSHOT" 2> "$EVIDENCE_DIR/diagnostics/route-gradient-screenshot-capture.txt"
if [[ -s "$SCREENSHOT" ]] && "$SCREENSHOT_PYTHON" "$CHECKER" "$SCREENSHOT" > "$CHECK_JSON" 2>&1; then
  record_check "route_screenshot_contains_electric_blue_start" true
  record_check "route_screenshot_contains_periwinkle_mid_and_destination_colours" true
else
  record_check "route_screenshot_contains_electric_blue_start" false
  record_check "route_screenshot_contains_periwinkle_mid_and_destination_colours" false
fi
if [[ -s "$SCREENSHOT" ]]; then
  record_check "route_gradient_screenshot_captured" true
else
  record_check "route_gradient_screenshot_captured" false
fi
