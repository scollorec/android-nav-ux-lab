#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/.github/scripts/drawer-scenario.sh"
LAUNCHER="$ROOT/.github/scripts/launch-emulator-and-smoke.sh"
WORKFLOW="$ROOT/.github/workflows/android-nav-emulator-smoke.yml"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

bash -n "$SCRIPT"
grep -q 'bash "$SCRIPT_DIR/drawer-scenario.sh"' "$LAUNCHER"
grep -q 'bash tests/test-drawer-scenario.sh' "$WORKFLOW"
grep -q 'drawer-open.png' "$SCRIPT"
grep -q 'text="APEX DRIVE"' "$SCRIPT"
grep -q 'text="QUICK WAYPOINTS"' "$SCRIPT"
grep -q 'text="ROUTE PREVIEW"' "$SCRIPT"
grep -q 'Showing a Map created with MapLibre' "$SCRIPT"
if grep -Eq '^  (push|pull_request|pull_request_target):' "$WORKFLOW"; then
  echo "The UX Lab workflow must remain repository-dispatch/manual-only." >&2
  exit 1
fi

mkdir -p "$TMP/bin" "$TMP/evidence/diagnostics"
cat > "$TMP/bin/adb" <<'ADB'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" == "-s" ]]; then shift 2; fi
case "${1:-}" in
  shell)
    case "${2:-}" in
      wm) echo "Physical size: 1080x1920" ;;
      input)
        [[ "${3:-}" == "tap" ]] || exit 8
        printf '%s %s\n' "${4:-}" "${5:-}" > "$MOCK_TAP_LOG"
        ;;
      uiautomator) echo "UI hierchary dumped to: /sdcard/drawer-window.xml" ;;
      dumpsys) echo "Mock activity state" ;;
    esac
    ;;
  pull)
    if [[ "${MOCK_DRAWER_PRESENT:-1}" == "1" ]]; then
      printf '<hierarchy><node package="%s" text="APEX DRIVE"/><node package="%s" text="QUICK WAYPOINTS"/><node package="%s" text="ROUTE PREVIEW"/><node package="%s" content-desc="Showing a Map created with MapLibre."/></hierarchy>\n' "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" > "$3"
    else
      printf '<hierarchy><node package="%s" content-desc="Showing a Map created with MapLibre."/></hierarchy>\n' "$EXPECTED_PACKAGE" > "$3"
    fi
    ;;
  exec-out) printf 'mock-png-data\n' ;;
esac
ADB
chmod +x "$TMP/bin/adb"
export PATH="$TMP/bin:$PATH"
export ADB_BIN=adb EXPECTED_PACKAGE="com.example.nav" ANDROID_SERIAL="emulator-5554"
export MOCK_TAP_LOG="$TMP/tap.log"

EVIDENCE_DIR="$TMP/evidence" DRAWER_SETTLE_SECONDS=0 bash "$SCRIPT"
grep -q '^43 960$' "$MOCK_TAP_LOG"
test -s "$TMP/evidence/screenshots/drawer-open.png"
python3 - "$TMP/evidence/junit-drawer.xml" <<'PY'
import sys
import xml.etree.ElementTree as ET
suite = ET.parse(sys.argv[1]).getroot()
assert suite.attrib["tests"] == "5", suite.attrib
assert suite.attrib["failures"] == "0", suite.attrib
assert {case.attrib["name"] for case in suite.findall("testcase")} == {
    "drawer_hierarchy_belongs_to_production_app",
    "drawer_and_quick_waypoints_are_visible",
    "route_preview_section_is_visible",
    "live_map_remains_mounted_under_drawer",
    "drawer_open_screenshot_captured",
}
PY

if MOCK_DRAWER_PRESENT=0 EVIDENCE_DIR="$TMP/negative" DRAWER_SETTLE_SECONDS=0 bash "$SCRIPT" > "$TMP/negative.log" 2>&1; then
  echo "Expected closed drawer to fail the visible-section assertions." >&2
  exit 1
fi
grep -q 'name="drawer_and_quick_waypoints_are_visible"><failure' "$TMP/negative/junit-drawer.xml"
echo "All drawer-open screenshot regression tests passed."
