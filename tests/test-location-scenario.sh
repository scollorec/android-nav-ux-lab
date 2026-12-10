#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/.github/scripts/location-scenario.sh"
CHECKER="$ROOT/scripts/check-location-marker.py"
WORKFLOW="$ROOT/.github/workflows/android-nav-emulator-smoke.yml"
LAUNCHER="$ROOT/.github/scripts/launch-emulator-and-smoke.sh"
SMOKE="$ROOT/.github/scripts/emulator-smoke.sh"
PYTHON="${SCREENSHOT_PYTHON:-python3}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

bash -n "$SCRIPT"
"$PYTHON" -m py_compile "$CHECKER"

if [[ -f "$LAUNCHER" && -f "$SMOKE" && -f "$WORKFLOW" ]]; then
  grep -q 'bash "$SCRIPT_DIR/location-scenario.sh"' "$LAUNCHER"
  grep -q 'ENABLE_LOCATION_SCENARIOS=1' "$LAUNCHER"
  grep -q 'pm grant "$EXPECTED_PACKAGE" android.permission.ACCESS_FINE_LOCATION' "$SMOKE"
  grep -q 'emu geo fix "$INITIAL_FIX_LONGITUDE" "$INITIAL_FIX_LATITUDE"' "$SMOKE"
  grep -q 'bash tests/test-location-scenario.sh' "$WORKFLOW"
  grep -q '^  workflow_dispatch:' "$WORKFLOW"
  grep -q 'feature/uxlab-gps-location-follow-t1' "$WORKFLOW"
  if grep -Eq '^  (push|pull_request|pull_request_target):' "$WORKFLOW"; then
    echo "The workflow must remain repository_dispatch/manual-only" >&2
    exit 1
  fi
fi

"$PYTHON" - "$TMP" <<'PY'
import sys
from pathlib import Path
from PIL import Image, ImageDraw

root = Path(sys.argv[1])
width, height = 480, 800


def scene(name, background_id, center):
    backgrounds = [
        (25, 30, 36),
        (35, 29, 24),
        (22, 36, 31),
        (42, 27, 38),
        (27, 40, 35),
    ]
    image = Image.new("RGB", (width, height), backgrounds[background_id])
    draw = ImageDraw.Draw(image)
    # Draw a stable but visibly different street grid for each viewport.
    offset = background_id * 11
    for x in range(10 + offset, width, 54):
        draw.line((x, 0, x - 110, height), fill=(80, 83, 86), width=2)
    for y in range(18 + offset, height, 62):
        draw.line((0, y, width, y + 31), fill=(105, 108, 111), width=2)
    if center is not None:
        x, y = center
        draw.ellipse((x - 65, y - 65, x + 65, y + 65), fill=(55, 68, 112))
        draw.polygon([(x, y - 20), (x + 11, y + 13), (x, y + 6), (x - 11, y + 13)], fill=(255, 255, 255))
    image.save(root / name)


scene("centre.png", 0, (240, 400))
scene("changed-screen.png", 1, (240, 400))
scene("pan.png", 2, (95, 610))
scene("suspended.png", 2, (125, 625))  # Only the marker moves; map pixels stay fixed.
scene("recentered.png", 3, (240, 400))
scene("followed.png", 4, (240, 400))
scene("road-only.png", 2, None)
Image.new("RGB", (width, height), (25, 30, 36)).save(root / "missing.png")
PY

"$PYTHON" "$CHECKER" "$TMP/centre.png" --expect centered >/dev/null
"$PYTHON" "$CHECKER" "$TMP/changed-screen.png" --expect centered --compare-to "$TMP/centre.png" >/dev/null
"$PYTHON" "$CHECKER" "$TMP/pan.png" --expect off-centre >/dev/null
"$PYTHON" "$CHECKER" "$TMP/suspended.png" --expect off-centre --compare-to "$TMP/pan.png" --min-background-difference 0 --max-background-difference 0.01 --marker-must-move-from "$TMP/pan.png" >/dev/null
"$PYTHON" "$CHECKER" "$TMP/followed.png" --expect centered --compare-to "$TMP/recentered.png" --min-background-difference 0.01 >/dev/null
if "$PYTHON" "$CHECKER" "$TMP/road-only.png" --expect centered >/dev/null 2>&1; then
  echo "Expected neutral road-grid pixels without a GPS halo to fail" >&2
  exit 1
fi
if "$PYTHON" "$CHECKER" "$TMP/centre.png" --expect centered --compare-to "$TMP/centre.png" >/dev/null 2>&1; then
  echo "Expected unchanged map background to fail" >&2
  exit 1
fi
if "$PYTHON" "$CHECKER" "$TMP/missing.png" --expect centered >/dev/null 2>&1; then
  echo "Expected missing marker image to fail" >&2
  exit 1
fi
if "$PYTHON" "$CHECKER" "$TMP/pan.png" --expect off-centre --compare-to "$TMP/pan.png" --min-background-difference 0 --max-background-difference 0.01 --marker-must-move-from "$TMP/pan.png" >/dev/null 2>&1; then
  echo "Expected a recentered camera to fail the suspended-background stability assertion" >&2
  exit 1
fi

mkdir -p "$TMP/bin"
cat > "$TMP/bin/adb" <<'ADB'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" == "-s" ]]; then shift 2; fi
STATE_FILE="$MOCK_STATE_FILE"
case "${1:-}" in
  emu)
    [[ "${2:-}" == "geo" && "${3:-}" == "fix" ]] || exit 9
    printf '%s %s\n' "${4:-}" "${5:-}" >> "$MOCK_GEO_LOG"
    case "${4:-}" in
      2.5000|2.5) printf 'second\n' > "$STATE_FILE" ;;
      2.5030) printf 'suspended\n' > "$STATE_FILE" ;;
      2.5080) printf 'followed\n' > "$STATE_FILE" ;;
      *) printf 'second\n' > "$STATE_FILE" ;;
    esac
    exit 0
    ;;
  shell)
    case "${2:-}" in
      wm) echo "Physical size: 480x800" ;;
      input)
        case "${3:-}" in
          swipe)
            if (( ${4:-0} > 300 )); then
              printf 'pan\n' > "$STATE_FILE"
            fi
            ;;
          tap)
            if [[ "$(cat "$STATE_FILE")" == "drawer-open" ]] && (( ${5:-0} > 500 )); then
              printf 'recentered\n' > "$STATE_FILE"
            else
              printf 'drawer-open\n' > "$STATE_FILE"
            fi
            ;;
        esac
        ;;
      uiautomator) exit 0 ;;
      dumpsys) echo "Mock dumpsys location" ;;
    esac
    exit 0
    ;;
  pull)
    case "$3" in
      *location-recenter-window.xml)
        if [[ "$(cat "$STATE_FILE")" == "drawer-open" ]]; then
          printf '<hierarchy><node package="%s" clickable="true" bounds="[140,640][310,760]"><node package="%s" text="Recenter map" clickable="false" bounds="[150,650][300,750]"/></node></hierarchy>\n' "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" > "$3"
        else
          printf '<hierarchy><node package="%s"/></hierarchy>\n' "$EXPECTED_PACKAGE" > "$3"
        fi
        ;;
      *)
        printf '<hierarchy><node package="%s"/></hierarchy>\n' "$EXPECTED_PACKAGE" > "$3"
        ;;
    esac
    exit 0
    ;;
  exec-out)
    case "$(cat "$STATE_FILE")" in
      second) cat "$MOCK_CHANGED_SCREENSHOT" ;;
      pan) cat "$MOCK_PAN_SCREENSHOT" ;;
      suspended) cat "$MOCK_SUSPENDED_SCREENSHOT" ;;
      recentered) cat "$MOCK_RECENTERED_SCREENSHOT" ;;
      followed) cat "$MOCK_FOLLOWED_SCREENSHOT" ;;
      *) cat "$MOCK_CENTERED_SCREENSHOT" ;;
    esac
    exit 0
    ;;
  logcat) exit 0 ;;
esac
ADB
chmod +x "$TMP/bin/adb"

export PATH="$TMP/bin:$PATH"
export EXPECTED_PACKAGE="com.example.nav"
export ANDROID_SERIAL="emulator-5554"
export SCREENSHOT_PYTHON="$PYTHON"
export MOCK_STATE_FILE="$TMP/state"
export MOCK_GEO_LOG="$TMP/geo.log"
export MOCK_CENTERED_SCREENSHOT="$TMP/centre.png"
export MOCK_CHANGED_SCREENSHOT="$TMP/changed-screen.png"
export MOCK_PAN_SCREENSHOT="$TMP/pan.png"
export MOCK_SUSPENDED_SCREENSHOT="$TMP/suspended.png"
export MOCK_RECENTERED_SCREENSHOT="$TMP/recentered.png"
export MOCK_FOLLOWED_SCREENSHOT="$TMP/followed.png"
printf 'centered\n' > "$MOCK_STATE_FILE"
mkdir -p "$TMP/evidence/diagnostics"
printf 'location_permissions=coarse,fine\n' > "$TMP/evidence/diagnostics/location-test-fixture.txt"

EVIDENCE_DIR="$TMP/evidence" LOCATION_SCENARIO_TIMEOUT_SECONDS=2 bash "$SCRIPT"
"$PYTHON" - "$TMP/evidence/junit-location.xml" <<'PYXML'
import sys
import xml.etree.ElementTree as ET
suite = ET.parse(sys.argv[1]).getroot()
expected = {
    "foreground_location_permissions_granted_before_app_launch",
    "initial_synthetic_location_marker_is_centered",
    "second_distant_synthetic_fix_updates_location_and_map",
    "manual_map_pan_changes_map_viewport",
    "manual_pan_suspends_follow_on_subsequent_gps_fix",
    "real_recenter_map_control_found_and_tapped",
    "explicit_recenter_restores_camera_to_current_location",
    "subsequent_gps_fix_keeps_camera_following_after_recenter",
}
actual = {node.attrib["name"] for node in suite.findall("testcase")}
assert suite.attrib["tests"] == "8", suite.attrib
assert suite.attrib["failures"] == "0", suite.attrib
assert actual == expected, actual
PYXML

grep -Eq '2\.5000? 48\.8606' "$MOCK_GEO_LOG"
grep -Eq '2\.5030 48\.8606' "$MOCK_GEO_LOG"
grep -Eq '2\.5080 48\.8606' "$MOCK_GEO_LOG"
echo "All synthetic location, follow-suspension and recenter-recovery regression tests passed."
