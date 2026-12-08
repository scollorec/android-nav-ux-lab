#!/usr/bin/env bash
set -Eeuo pipefail

: "${EXPECTED_PACKAGE:?EXPECTED_PACKAGE is required}"
: "${SCREENSHOT_PYTHON:?SCREENSHOT_PYTHON is required}"

ANDROID_SERIAL="${ANDROID_SERIAL:-emulator-${EMULATOR_PORT:-5554}}"
ADB_BIN="${ADB_BIN:-adb}"
EVIDENCE_DIR="${EVIDENCE_DIR:-evidence}"
LAB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
CHECKER="${LOCATION_MARKER_CHECKER:-$LAB_ROOT/scripts/check-location-marker.py}"
LOCATION_TIMEOUT_SECONDS="${LOCATION_SCENARIO_TIMEOUT_SECONDS:-90}"
SECOND_LONGITUDE="${SECOND_FIX_LONGITUDE:-2.5000}"
SECOND_LATITUDE="${SECOND_FIX_LATITUDE:-48.8606}"

mkdir -p "$EVIDENCE_DIR/screenshots" "$EVIDENCE_DIR/diagnostics"
checks=0
failures=0
: > "$EVIDENCE_DIR/junit-location-cases.xml"

adb_cmd() { "$ADB_BIN" -s "$ANDROID_SERIAL" "$@"; }

record_check() {
  local name="$1" passed="$2"
  checks=$((checks + 1))
  if [[ "$passed" == "true" ]]; then
    printf '  <testcase classname="android.nav.location" name="%s"/>\n' "$name" >> "$EVIDENCE_DIR/junit-location-cases.xml"
  else
    failures=$((failures + 1))
    printf '  <testcase classname="android.nav.location" name="%s"><failure message="Assertion failed: %s"/></testcase>\n' "$name" "$name" >> "$EVIDENCE_DIR/junit-location-cases.xml"
  fi
}

finish_location_test() {
  local rc=$?
  trap - EXIT
  set +e
  adb_cmd shell dumpsys location > "$EVIDENCE_DIR/diagnostics/location-provider-dump.txt" 2>&1
  adb_cmd shell dumpsys activity activities > "$EVIDENCE_DIR/diagnostics/location-activities.txt" 2>&1
  adb_cmd shell uiautomator dump /sdcard/location-window.xml > "$EVIDENCE_DIR/diagnostics/location-uiautomator-dump.txt" 2>&1
  adb_cmd pull /sdcard/location-window.xml "$EVIDENCE_DIR/diagnostics/location-window.xml" >> "$EVIDENCE_DIR/diagnostics/location-uiautomator-dump.txt" 2>&1
  adb_cmd logcat -d -t 8000 -b all > "$EVIDENCE_DIR/diagnostics/location-logcat.txt" 2>&1
  {
    printf '<testsuite name="android-nav-synthetic-location" tests="%s" failures="%s" errors="0" skipped="0">\n' "$checks" "$failures"
    cat "$EVIDENCE_DIR/junit-location-cases.xml"
    printf '</testsuite>\n'
  } > "$EVIDENCE_DIR/junit-location.xml"
  if [[ "$rc" -ne 0 || "$failures" -ne 0 ]]; then
    echo "::error::Synthetic location scenarios failed (script_exit=$rc, assertion_failures=$failures)."
    exit 1
  fi
  echo "Synthetic location scenarios passed: permission grant, initial location marker, second distant GPS fix, and map pan viewport change."
}
trap finish_location_test EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

wait_for_centered_marker() {
  local screenshot="$1" output="$2" compare_to="${3:-}" deadline
  deadline=$((SECONDS + LOCATION_TIMEOUT_SECONDS))
  while (( SECONDS < deadline )); do
    if adb_cmd exec-out screencap -p > "$screenshot" 2> "$output.capture.log"; then
      local -a args=("$SCREENSHOT_PYTHON" "$CHECKER" "$screenshot" --expect centered)
      [[ -z "$compare_to" ]] || args+=(--compare-to "$compare_to")
      if "${args[@]}" > "$output" 2>&1; then return 0; fi
    fi
    sleep 2
  done
  return 1
}

if grep -Fq 'location_permissions=coarse,fine' "$EVIDENCE_DIR/diagnostics/location-test-fixture.txt" 2>/dev/null; then
  record_check "foreground_location_permissions_granted_before_app_launch" true
else
  record_check "foreground_location_permissions_granted_before_app_launch" false
fi

if wait_for_centered_marker "$EVIDENCE_DIR/screenshots/location-initial.png" "$EVIDENCE_DIR/diagnostics/location-initial-marker-check.json"; then
  record_check "initial_synthetic_location_marker_is_centered" true
else
  record_check "initial_synthetic_location_marker_is_centered" false
fi

# The previous second fix was only ~3 km away. Google Play services throttled
# delivery as "too close"; move >10 km to force a distinct fused-location update.
if adb_cmd emu geo fix "$SECOND_LONGITUDE" "$SECOND_LATITUDE" 35 8 0 > "$EVIDENCE_DIR/diagnostics/location-second-fix.txt" 2>&1; then
  sleep 8
  if wait_for_centered_marker "$EVIDENCE_DIR/screenshots/location-second-fix.png" "$EVIDENCE_DIR/diagnostics/location-second-marker-check.json" "$EVIDENCE_DIR/screenshots/location-initial.png"; then
    record_check "second_distant_synthetic_fix_updates_location_and_map" true
  else
    record_check "second_distant_synthetic_fix_updates_location_and_map" false
  fi
else
  record_check "second_distant_synthetic_fix_updates_location_and_map" false
fi

# Panning is verified by a real map viewport pixel change. The current app
# does not expose a semantic recenter control in its accessibility tree, so
# this harness no longer invents one or claims a recenter assertion.
swipe_points="$("$SCREENSHOT_PYTHON" - "$EVIDENCE_DIR/screenshots/location-second-fix.png" <<'PY'
import sys
from PIL import Image
with Image.open(sys.argv[1]) as image:
    width, height = image.size
print(int(width * 0.83), int(height * 0.52), int(width * 0.35), int(height * 0.76))
PY
)" || swipe_points=""
if [[ -n "$swipe_points" ]]; then
  read -r start_x start_y end_x end_y <<< "$swipe_points"
else
  start_x=850; start_y=1000; end_x=350; end_y=1450
fi
if adb_cmd shell input swipe "$start_x" "$start_y" "$end_x" "$end_y" 600 > "$EVIDENCE_DIR/diagnostics/location-map-pan.txt" 2>&1; then
  sleep 2
  adb_cmd exec-out screencap -p > "$EVIDENCE_DIR/screenshots/location-after-pan.png"
  if "$SCREENSHOT_PYTHON" - "$EVIDENCE_DIR/screenshots/location-second-fix.png" "$EVIDENCE_DIR/screenshots/location-after-pan.png" > "$EVIDENCE_DIR/diagnostics/location-after-pan-check.json" <<'PY'
import json, sys
from PIL import Image, ImageChops
before = Image.open(sys.argv[1]).convert("RGB")
after = Image.open(sys.argv[2]).convert("RGB")
if before.size != after.size:
    after = after.resize(before.size)
diff = ImageChops.difference(before, after)
changed = sum(1 for pixel in diff.getdata() if max(pixel) >= 24)
ratio = changed / (before.width * before.height)
print(json.dumps({"ok": ratio >= 0.01, "viewport_difference_ratio": round(ratio, 4)}))
raise SystemExit(0 if ratio >= 0.01 else 1)
PY
  then
    record_check "manual_map_pan_changes_map_viewport" true
  else
    record_check "manual_map_pan_changes_map_viewport" false
  fi
else
  record_check "manual_map_pan_changes_map_viewport" false
fi
