#!/usr/bin/env bash
set -Eeuo pipefail

: "${EXPECTED_PACKAGE:?EXPECTED_PACKAGE is required}"

ANDROID_SERIAL="${ANDROID_SERIAL:-emulator-${EMULATOR_PORT:-5554}}"
ADB_BIN="${ADB_BIN:-adb}"
EVIDENCE_DIR="${EVIDENCE_DIR:-evidence}"
SETTLE_SECONDS="${DRAWER_SETTLE_SECONDS:-1}"
LAB_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCREENSHOT_PYTHON="${SCREENSHOT_PYTHON:-python3}"
MAP_CHECKER="${DRAWER_MAP_CHECKER:-$LAB_ROOT/scripts/check-drawer-map-visible.py}"

mkdir -p "$EVIDENCE_DIR/screenshots" "$EVIDENCE_DIR/diagnostics"
UI_XML="$EVIDENCE_DIR/diagnostics/drawer-window.xml"
SCREENSHOT="$EVIDENCE_DIR/screenshots/drawer-open.png"
checks=0
failures=0
: > "$EVIDENCE_DIR/junit-drawer-cases.xml"

adb_cmd() { "$ADB_BIN" -s "$ANDROID_SERIAL" "$@"; }

record_check() {
  local name="$1" passed="$2"
  checks=$((checks + 1))
  if [[ "$passed" == "true" ]]; then
    printf '  <testcase classname="android.nav.drawer" name="%s"/>\n' "$name" >> "$EVIDENCE_DIR/junit-drawer-cases.xml"
  else
    failures=$((failures + 1))
    printf '  <testcase classname="android.nav.drawer" name="%s"><failure message="Assertion failed: %s"/></testcase>\n' "$name" "$name" >> "$EVIDENCE_DIR/junit-drawer-cases.xml"
  fi
}

finish_drawer_test() {
  local rc=$?
  trap - EXIT
  set +e
  adb_cmd shell dumpsys activity activities > "$EVIDENCE_DIR/diagnostics/drawer-activities.txt" 2>&1
  {
    printf '<testsuite name="android-nav-drawer-open" tests="%s" failures="%s" errors="0" skipped="0">\n' "$checks" "$failures"
    cat "$EVIDENCE_DIR/junit-drawer-cases.xml"
    printf '</testsuite>\n'
  } > "$EVIDENCE_DIR/junit-drawer.xml"
  if [[ "$rc" -ne 0 || "$failures" -ne 0 ]]; then
    echo "::error::Drawer-open capture failed (script_exit=$rc, assertion_failures=$failures)."
    exit 1
  fi
  echo "Production drawer-open screen captured; drawer content and exposed map pixels checked."
}
trap finish_drawer_test EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

size="$(adb_cmd shell wm size 2>/dev/null | tr -d '\r' | sed -nE 's/.*(Override|Physical) size: ([0-9]+)x([0-9]+).*/\2 \3/p' | tail -1)"
if [[ -n "$size" ]]; then
  read -r screen_width screen_height <<< "$size"
  tap_x="${DRAWER_TAP_X:-$((screen_width / 25))}"
  tap_y="${DRAWER_TAP_Y:-$((screen_height / 2))}"
else
  tap_x="${DRAWER_TAP_X:-42}"
  tap_y="${DRAWER_TAP_Y:-960}"
fi

# Tap inside the invisible left-edge activation target, not on the map or search field.
adb_cmd shell input tap "$tap_x" "$tap_y" > "$EVIDENCE_DIR/diagnostics/drawer-open-tap.txt" 2>&1
sleep "$SETTLE_SECONDS"
adb_cmd shell uiautomator dump /sdcard/drawer-window.xml > "$EVIDENCE_DIR/diagnostics/drawer-uiautomator-dump.txt" 2>&1
adb_cmd pull /sdcard/drawer-window.xml "$UI_XML" >> "$EVIDENCE_DIR/diagnostics/drawer-uiautomator-dump.txt" 2>&1
adb_cmd exec-out screencap -p > "$SCREENSHOT" 2> "$EVIDENCE_DIR/diagnostics/drawer-screenshot-capture.txt"

if grep -Fq "package=\"$EXPECTED_PACKAGE\"" "$UI_XML"; then
  record_check "drawer_hierarchy_belongs_to_production_app" true
else
  record_check "drawer_hierarchy_belongs_to_production_app" false
fi

if grep -Fq 'text="APEX DRIVE"' "$UI_XML" && grep -Fq 'text="QUICK WAYPOINTS"' "$UI_XML"; then
  record_check "drawer_and_quick_waypoints_are_visible" true
else
  record_check "drawer_and_quick_waypoints_are_visible" false
fi

if grep -Fq 'text="ROUTE PREVIEW"' "$UI_XML"; then
  record_check "route_preview_section_is_visible" true
else
  record_check "route_preview_section_is_visible" false
fi

if [[ -s "$SCREENSHOT" ]] && "$SCREENSHOT_PYTHON" "$MAP_CHECKER" "$SCREENSHOT" > "$EVIDENCE_DIR/diagnostics/drawer-map-visibility-check.json" 2>&1; then
  record_check "exposed_map_strip_has_visual_detail" true
else
  record_check "exposed_map_strip_has_visual_detail" false
fi

if [[ -s "$SCREENSHOT" ]]; then
  record_check "drawer_open_screenshot_captured" true
else
  record_check "drawer_open_screenshot_captured" false
fi
