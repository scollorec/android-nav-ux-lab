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
SUSPENDED_FIX_LONGITUDE="${FOLLOW_SUSPEND_FIX_LONGITUDE:-2.5030}"
SUSPENDED_FIX_LATITUDE="${FOLLOW_SUSPEND_FIX_LATITUDE:-48.8606}"
RESUMED_FIX_LONGITUDE="${FOLLOW_RESUME_FIX_LONGITUDE:-2.5080}"
RESUMED_FIX_LATITUDE="${FOLLOW_RESUME_FIX_LATITUDE:-48.8606}"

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
  echo "Synthetic location scenarios passed: initial/second fixes, pan suspension, explicit recenter, and follow recovery."
}
trap finish_location_test EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

wait_for_marker() {
  local screenshot="$1" output="$2" expectation="$3" compare_to="${4:-}" min_difference="${5:-0.01}" max_difference="${6:-}" marker_from="${7:-}" deadline
  deadline=$((SECONDS + LOCATION_TIMEOUT_SECONDS))
  while (( SECONDS < deadline )); do
    if adb_cmd exec-out screencap -p > "$screenshot" 2> "$output.capture.log"; then
      local -a args=("$SCREENSHOT_PYTHON" "$CHECKER" "$screenshot" --expect "$expectation")
      if [[ -n "$compare_to" ]]; then
        args+=(--compare-to "$compare_to" --min-background-difference "$min_difference")
        [[ -z "$max_difference" ]] || args+=(--max-background-difference "$max_difference")
      fi
      [[ -z "$marker_from" ]] || args+=(--marker-must-move-from "$marker_from")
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

if wait_for_marker "$EVIDENCE_DIR/screenshots/location-initial.png" "$EVIDENCE_DIR/diagnostics/location-initial-marker-check.json" centered; then
  record_check "initial_synthetic_location_marker_is_centered" true
else
  record_check "initial_synthetic_location_marker_is_centered" false
fi

# A distant second fix confirms that fresh provider updates reach the app and
# the camera follows the new position before a manual gesture.
if adb_cmd emu geo fix "$SECOND_LONGITUDE" "$SECOND_LATITUDE" 35 8 0 > "$EVIDENCE_DIR/diagnostics/location-second-fix.txt" 2>&1; then
  sleep 8
  if wait_for_marker "$EVIDENCE_DIR/screenshots/location-second-fix.png" "$EVIDENCE_DIR/diagnostics/location-second-marker-check.json" centered "$EVIDENCE_DIR/screenshots/location-initial.png"; then
    record_check "second_distant_synthetic_fix_updates_location_and_map" true
  else
    record_check "second_distant_synthetic_fix_updates_location_and_map" false
  fi
else
  record_check "second_distant_synthetic_fix_updates_location_and_map" false
fi

# Pan far enough to make the location marker visibly off-centre. Compare full
# screenshot pixels to prove the map viewport really changed.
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

# A third fix is intentionally close enough to remain visible in the panned
# viewport but distant enough to pass the provider's 5 m update threshold.
# The marker must move off-centre while the background map remains stationary.
if adb_cmd emu geo fix "$SUSPENDED_FIX_LONGITUDE" "$SUSPENDED_FIX_LATITUDE" 35 8 0 > "$EVIDENCE_DIR/diagnostics/location-fix-while-pan-suspended.txt" 2>&1; then
  sleep 8
  if wait_for_marker "$EVIDENCE_DIR/screenshots/location-follow-suspended.png" "$EVIDENCE_DIR/diagnostics/location-follow-suspended-check.json" off-centre "$EVIDENCE_DIR/screenshots/location-after-pan.png" 0.0 0.01 "$EVIDENCE_DIR/screenshots/location-after-pan.png"; then
    record_check "manual_pan_suspends_follow_on_subsequent_gps_fix" true
  else
    record_check "manual_pan_suspends_follow_on_subsequent_gps_fix" false
  fi
else
  record_check "manual_pan_suspends_follow_on_subsequent_gps_fix" false
fi

# Recenter is an action in the real Map Controls drawer. Open the drawer,
# scroll its content until the action is visible, and tap its actual UI bounds.
size="$(adb_cmd shell wm size 2>/dev/null | tr -d '\r' | sed -nE 's/.*(Override|Physical) size: ([0-9]+)x([0-9]+).*/\2 \3/p' | tail -1)"
if [[ -n "$size" ]]; then
  read -r screen_width screen_height <<< "$size"
else
  screen_width=1080; screen_height=1920
fi
drawer_x=$((screen_width / 25))
drawer_y=$((screen_height / 2))
adb_cmd shell input tap "$drawer_x" "$drawer_y" > "$EVIDENCE_DIR/diagnostics/location-recenter-open-drawer.txt" 2>&1
sleep 1

recenter_bounds=""
for attempt in $(seq 1 10); do
  adb_cmd shell uiautomator dump /sdcard/location-recenter-window.xml > "$EVIDENCE_DIR/diagnostics/location-recenter-dump.txt" 2>&1 || true
  adb_cmd pull /sdcard/location-recenter-window.xml "$EVIDENCE_DIR/diagnostics/location-recenter-window.xml" >> "$EVIDENCE_DIR/diagnostics/location-recenter-dump.txt" 2>&1 || true
  recenter_bounds="$("$SCREENSHOT_PYTHON" - "$EVIDENCE_DIR/diagnostics/location-recenter-window.xml" <<'PY'
import re, sys
from pathlib import Path
import xml.etree.ElementTree as ET
path = Path(sys.argv[1])
if not path.exists():
    raise SystemExit(0)
try:
    root = ET.parse(path).getroot()
except ET.ParseError:
    raise SystemExit(0)
parents = {child: parent for parent in root.iter() for child in parent}
for node in root.iter():
    if node.attrib.get("text", "").strip().lower() == "recenter map":
        target = node
        while target in parents and parents[target].attrib.get("clickable") != "true":
            target = parents[target]
        match = re.fullmatch(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", target.attrib.get("bounds", ""))
        if match:
            x1, y1, x2, y2 = map(int, match.groups())
            print((x1+x2)//2, (y1+y2)//2)
            raise SystemExit(0)
raise SystemExit(0)
PY
)" || recenter_bounds=""
  if [[ -n "$recenter_bounds" ]]; then break; fi
  scroll_x=$((screen_width * 42 / 100))
  scroll_start=$((screen_height * 88 / 100))
  scroll_end=$((screen_height * 32 / 100))
  adb_cmd shell input swipe "$scroll_x" "$scroll_start" "$scroll_x" "$scroll_end" 450 > "$EVIDENCE_DIR/diagnostics/location-recenter-scroll-$attempt.txt" 2>&1
  sleep 0.4
done

if [[ -n "$recenter_bounds" ]]; then
  read -r recenter_x recenter_y <<< "$recenter_bounds"
  printf '%s %s\n' "$recenter_x" "$recenter_y" > "$EVIDENCE_DIR/diagnostics/location-recenter-tap-target.txt"
  if adb_cmd shell input tap "$recenter_x" "$recenter_y" > "$EVIDENCE_DIR/diagnostics/location-recenter-tap.txt" 2>&1; then
    record_check "real_recenter_map_control_found_and_tapped" true
  else
    record_check "real_recenter_map_control_found_and_tapped" false
  fi
else
  record_check "real_recenter_map_control_found_and_tapped" false
fi

if [[ -n "$recenter_bounds" ]]; then
  sleep 2
  if wait_for_marker "$EVIDENCE_DIR/screenshots/location-after-recenter.png" "$EVIDENCE_DIR/diagnostics/location-after-recenter-check.json" centered "$EVIDENCE_DIR/screenshots/location-after-pan.png"; then
    record_check "explicit_recenter_restores_camera_to_current_location" true
  else
    record_check "explicit_recenter_restores_camera_to_current_location" false
  fi
else
  record_check "explicit_recenter_restores_camera_to_current_location" false
fi

# A fourth, new fix proves recenter restored the ongoing follow behaviour, not
# merely a one-off camera animation.
if [[ -n "$recenter_bounds" ]] && adb_cmd emu geo fix "$RESUMED_FIX_LONGITUDE" "$RESUMED_FIX_LATITUDE" 35 8 0 > "$EVIDENCE_DIR/diagnostics/location-fix-after-recenter.txt" 2>&1; then
  sleep 8
  if wait_for_marker "$EVIDENCE_DIR/screenshots/location-follow-restored.png" "$EVIDENCE_DIR/diagnostics/location-follow-restored-check.json" centered "$EVIDENCE_DIR/screenshots/location-after-recenter.png"; then
    record_check "subsequent_gps_fix_keeps_camera_following_after_recenter" true
  else
    record_check "subsequent_gps_fix_keeps_camera_following_after_recenter" false
  fi
else
  record_check "subsequent_gps_fix_keeps_camera_following_after_recenter" false
fi
