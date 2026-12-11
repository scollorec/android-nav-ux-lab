#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/.github/scripts/route-line-scenario.sh"
CHECKER="$ROOT/scripts/check-route-gradient.py"
LAUNCHER="$ROOT/.github/scripts/launch-emulator-and-smoke.sh"
WORKFLOW="$ROOT/.github/workflows/android-nav-emulator-smoke.yml"
PYTHON_BIN="${SCREENSHOT_PYTHON:-python3}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

command -v "$PYTHON_BIN" >/dev/null
bash -n "$SCRIPT"
"$PYTHON_BIN" -m py_compile "$CHECKER"
grep -q 'bash "$SCRIPT_DIR/route-line-scenario.sh"' "$LAUNCHER"
grep -q 'bash tests/test-route-line-scenario.sh' "$WORKFLOW"
grep -q 'route-gradient.png' "$SCRIPT"
grep -q 'NOT TURN-BY-TURN' "$SCRIPT"

mkdir -p "$TMP/bin" "$TMP/evidence/diagnostics"
"$PYTHON_BIN" - "$TMP" <<'PY'
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

root = Path(sys.argv[1])
width, height = 1080, 2340
background = Image.new("RGB", (width, height), (17, 19, 23))
start = (210, 1480)
end = (840, 650)
stops = [
    (0.0, (62, 106, 225)),
    (0.7, (180, 196, 255)),
    (1.0, (219, 225, 255)),
]

def colour_at(t):
    for index in range(len(stops) - 1):
        left_t, left = stops[index]
        right_t, right = stops[index + 1]
        if t <= right_t:
            local = (t - left_t) / (right_t - left_t)
            return tuple(round(a + (b - a) * local) for a, b in zip(left, right))
    return stops[-1][1]

glow = Image.new("RGBA", (width, height), (0, 0, 0, 0))
glow_draw = ImageDraw.Draw(glow)
glow_draw.line((start, end), fill=(62, 106, 225, 130), width=26)
glow = glow.filter(ImageFilter.GaussianBlur(9))
positive = Image.alpha_composite(background.convert("RGBA"), glow).convert("RGB")
draw = ImageDraw.Draw(positive)
for index in range(400):
    t0 = index / 400
    t1 = (index + 1) / 400
    p0 = (round(start[0] + (end[0] - start[0]) * t0),
          round(start[1] + (end[1] - start[1]) * t0))
    p1 = (round(start[0] + (end[0] - start[0]) * t1),
          round(start[1] + (end[1] - start[1]) * t1))
    draw.line((p0, p1), fill=colour_at((t0 + t1) / 2), width=13)
positive.save(root / "route-gradient-positive.png")
background.save(root / "route-gradient-negative.png")
PY

cat > "$TMP/bin/adb" <<'ADB'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" == "-s" ]]; then shift 2; fi
case "${1:-}" in
  shell)
    case "${2:-}" in
      am) exit 0 ;;
      monkey) echo "Events injected: 1" ;;
      input)
        [[ "${3:-}" == "tap" ]] || exit 8
        printf '%s %s\n' "${4:-}" "${5:-}" > "$MOCK_TAP_LOG"
        ;;
      uiautomator) echo "UI hierarchy dumped to: /sdcard/route-gradient-window.xml" ;;
      dumpsys) echo "Mock activity state" ;;
    esac
    ;;
  emu) echo "OK" ;;
  pull)
    printf '<hierarchy><node package="%s" text="ROUTE PREVIEW"/><node package="%s" text="NOT TURN-BY-TURN"/></hierarchy>\n' "$EXPECTED_PACKAGE" "$EXPECTED_PACKAGE" > "$3"
    ;;
  exec-out) cat "$MOCK_ROUTE_SCREENSHOT" ;;
esac
ADB
chmod +x "$TMP/bin/adb"
export PATH="$TMP/bin:$PATH"
export ADB_BIN=adb EXPECTED_PACKAGE="com.example.nav" ANDROID_SERIAL="emulator-5554"
export SCREENSHOT_PYTHON="$PYTHON_BIN"
export MOCK_TAP_LOG="$TMP/tap.log"
export MOCK_ROUTE_SCREENSHOT="$TMP/route-gradient-positive.png"

EVIDENCE_DIR="$TMP/evidence" ROUTE_LINE_READY_TIMEOUT_SECONDS=1 bash "$SCRIPT"
grep -Fxq "800 1200" "$MOCK_TAP_LOG"
test -s "$TMP/evidence/screenshots/route-gradient.png"
"$PYTHON_BIN" - "$TMP/evidence/junit-route-line.xml" <<'PY'
import sys
import xml.etree.ElementTree as ET
suite = ET.parse(sys.argv[1]).getroot()
expected = {
    "route_screen_belongs_to_production_app",
    "real_route_preview_completed",
    "route_screenshot_contains_electric_blue_start",
    "route_screenshot_contains_periwinkle_mid_and_destination_colours",
    "route_gradient_screenshot_captured",
}
actual = {case.attrib["name"] for case in suite.findall("testcase")}
assert suite.attrib["tests"] == "5", suite.attrib
assert suite.attrib["failures"] == "0", suite.attrib
assert actual == expected, actual
PY

export MOCK_ROUTE_SCREENSHOT="$TMP/route-gradient-negative.png"
if EVIDENCE_DIR="$TMP/negative" ROUTE_LINE_READY_TIMEOUT_SECONDS=1 bash "$SCRIPT" > "$TMP/negative.log" 2>&1; then
  echo "Expected a route screenshot without a gradient to fail." >&2
  exit 1
fi
grep -q 'name="route_screenshot_contains_electric_blue_start"><failure' "$TMP/negative/junit-route-line.xml"
grep -q 'name="route_screenshot_contains_periwinkle_mid_and_destination_colours"><failure' "$TMP/negative/junit-route-line.xml"

echo "All route-line screenshot regression tests passed."
