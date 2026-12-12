#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/.github/scripts/drawer-scenario.sh"
CHECKER="$ROOT/scripts/check-drawer-map-visible.py"
LAUNCHER="$ROOT/.github/scripts/launch-emulator-and-smoke.sh"
WORKFLOW="$ROOT/.github/workflows/android-nav-emulator-smoke.yml"
PYTHON_BIN="${SCREENSHOT_PYTHON:-python3}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

command -v "$PYTHON_BIN" >/dev/null
bash -n "$SCRIPT"
"$PYTHON_BIN" -m py_compile "$CHECKER"
grep -q 'bash "$SCRIPT_DIR/drawer-scenario.sh"' "$LAUNCHER"
grep -q 'bash tests/test-drawer-scenario.sh' "$WORKFLOW"
grep -q 'drawer-open.png' "$SCRIPT"
grep -q 'text="APEX DRIVE"' "$SCRIPT"
grep -q 'text="QUICK WAYPOINTS"' "$SCRIPT"
grep -q 'text="ROUTE PREVIEW"' "$SCRIPT"
grep -q 'Map layer settings' "$SCRIPT"
grep -q 'text="Water"' "$SCRIPT"
grep -q 'text="Road network"' "$SCRIPT"
grep -q 'map-layer-settings.png' "$SCRIPT"
grep -q 'check-drawer-map-visible.py' "$SCRIPT"
if grep -Eq '^  (push|pull_request|pull_request_target):' "$WORKFLOW"; then
  echo "The UX Lab workflow must remain repository-dispatch/manual-only." >&2
  exit 1
fi

mkdir -p "$TMP/bin" "$TMP/evidence/diagnostics"
"$PYTHON_BIN" - "$TMP" <<'PY'
import sys
from pathlib import Path
from PIL import Image, ImageDraw

root = Path(sys.argv[1])
width, height = 1080, 2340
# A realistic dark map texture is visible only in the exposed right-hand strip.
image = Image.new("RGB", (width, height), (8, 9, 12))
draw = ImageDraw.Draw(image)
left = int(width * 0.82)
for x in range(left + 8, width, 34):
    draw.line((x, 0, x - 70, height), fill=(37, 43, 52), width=2)
for y in range(25, height, 48):
    draw.line((left, y, width, y + 22), fill=(28, 34, 43), width=2)
draw.line((left + 30, 180, width - 12, 700), fill=(76, 80, 90), width=4)
draw.line((left + 60, 950, width - 5, 1510), fill=(65, 70, 79), width=3)
image.save(root / "drawer-with-map.png")
Image.new("RGB", (width, height), (8, 9, 12)).save(root / "drawer-without-map.png")
PY

cat > "$TMP/bin/adb" <<'ADB'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" == "-s" ]]; then shift 2; fi
case "${1:-}" in
  shell)
    case "${2:-}" in
      wm) printf "Physical size: 1080x1920\nOverride size: 1080x2340\n" ;;
      input)
        [[ "${3:-}" == "tap" ]] || exit 8
        printf '%s %s\n' "${4:-}" "${5:-}" >> "$MOCK_TAP_LOG"
        ;;
      uiautomator) echo "UI hierarchy dumped to: /sdcard/drawer-window.xml" ;;
      dumpsys) echo "Mock activity state" ;;
    esac
    ;;
  pull)
    if [[ "${MOCK_DRAWER_PRESENT:-1}" == "1" ]]; then
      if [[ "${MOCK_CLICKABLE_ANCESTOR:-0}" == "1" ]]; then
        # The text label is not clickable; its row container is. The tap
        # must use the nearest clickable ancestor's bounds (centre 440,1700),
        # not the smaller label bounds (centre 300,1700).
        printf '<hierarchy><node package="%s" text="APEX DRIVE"/><node package="%s" text="QUICK WAYPOINTS"/><node package="%s" text="ROUTE PREVIEW"/><node package="%s" clickable="true" bounds="[30,1650][850,1750]"><node package="%s" text="Map layer settings" clickable="false" bounds="[200,1680][400,1720]"/></node><node package="%s" text="Water"/><node package="%s" text="Road network"/><node package="%s" text="Buildings"/></hierarchy>\n' "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" > "$3"
      else
        # Also cover a Map layer settings node that is itself clickable.
        printf '<hierarchy><node package="%s" text="APEX DRIVE"/><node package="%s" text="QUICK WAYPOINTS"/><node package="%s" text="ROUTE PREVIEW"/><node package="%s" text="Map layer settings" clickable="true" bounds="[30,1650][850,1750]"/><node package="%s" text="Water"/><node package="%s" text="Road network"/><node package="%s" text="Buildings"/></hierarchy>\n' "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" > "$3"
      fi
    else
      printf '<hierarchy><node package="%s"/></hierarchy>\n' "$EXPECTED_PACKAGE" > "$3"
    fi
    ;;
  exec-out)
    if [[ "${MOCK_MAP_VISIBLE:-1}" == "1" ]]; then
      cat "$MOCK_DRAWER_SCREENSHOT"
    else
      cat "$MOCK_BLANK_SCREENSHOT"
    fi
    ;;
esac
ADB
chmod +x "$TMP/bin/adb"
export PATH="$TMP/bin:$PATH"
export ADB_BIN=adb EXPECTED_PACKAGE="com.example.nav" ANDROID_SERIAL="emulator-5554"
export SCREENSHOT_PYTHON="$PYTHON_BIN"
export MOCK_TAP_LOG="$TMP/tap.log"
export MOCK_DRAWER_SCREENSHOT="$TMP/drawer-with-map.png"
export MOCK_BLANK_SCREENSHOT="$TMP/drawer-without-map.png"

EVIDENCE_DIR="$TMP/evidence" DRAWER_SETTLE_SECONDS=0 bash "$SCRIPT"
grep -Fxq "43 1170" "$MOCK_TAP_LOG"
grep -Fxq "440 1700" "$MOCK_TAP_LOG"
test -s "$TMP/evidence/screenshots/drawer-open.png"
"$PYTHON_BIN" - "$TMP/evidence/junit-drawer.xml" <<'PY'
import sys
import xml.etree.ElementTree as ET
suite = ET.parse(sys.argv[1]).getroot()
expected = {
    "drawer_hierarchy_belongs_to_production_app",
    "drawer_and_quick_waypoints_are_visible",
    "route_preview_section_is_visible",
    "exposed_map_strip_has_visual_detail",
    "drawer_open_screenshot_captured",
    "map_layer_settings_action_found_and_tapped",
    "map_layer_settings_dialog_shows_individual_layer_switches",
}
actual = {case.attrib["name"] for case in suite.findall("testcase")}
assert suite.attrib["tests"] == "7", suite.attrib
assert suite.attrib["failures"] == "0", suite.attrib
assert actual == expected, actual
PY

# Exercise a non-clickable label nested inside a clickable row/container.
# The parser must select the nearest clickable ancestor's full tap bounds.
: > "$MOCK_TAP_LOG"
MOCK_CLICKABLE_ANCESTOR=1 EVIDENCE_DIR="$TMP/ancestor-evidence" DRAWER_SETTLE_SECONDS=0 bash "$SCRIPT"
grep -Fxq "43 1170" "$MOCK_TAP_LOG"
grep -Fxq "440 1700" "$MOCK_TAP_LOG"
"$PYTHON_BIN" - "$TMP/ancestor-evidence/junit-drawer.xml" <<'PYXML'
import sys
import xml.etree.ElementTree as ET
suite = ET.parse(sys.argv[1]).getroot()
assert suite.attrib["tests"] == "7", suite.attrib
assert suite.attrib["failures"] == "0", suite.attrib
PYXML

if MOCK_DRAWER_PRESENT=0 EVIDENCE_DIR="$TMP/negative-drawer" DRAWER_SETTLE_SECONDS=0 bash "$SCRIPT" > "$TMP/negative-drawer.log" 2>&1; then
  echo "Expected closed drawer to fail the visible-section assertions." >&2
  exit 1
fi
grep -q 'name="drawer_and_quick_waypoints_are_visible"><failure' "$TMP/negative-drawer/junit-drawer.xml"

if MOCK_MAP_VISIBLE=0 EVIDENCE_DIR="$TMP/negative-map" DRAWER_SETTLE_SECONDS=0 bash "$SCRIPT" > "$TMP/negative-map.log" 2>&1; then
  echo "Expected a blank exposed map strip to fail the pixel assertion." >&2
  exit 1
fi
grep -q 'name="exposed_map_strip_has_visual_detail"><failure' "$TMP/negative-map/junit-drawer.xml"

echo "All drawer-open screenshot regression tests passed."
