#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SCRIPT="$ROOT/.github/scripts/park-style-scenario.sh"
CHECKER="$ROOT/scripts/check-park-fill.py"
LAUNCHER="$ROOT/.github/scripts/launch-emulator-and-smoke.sh"
WORKFLOW="$ROOT/.github/workflows/android-nav-emulator-smoke.yml"
PYTHON_BIN="${SCREENSHOT_PYTHON:-python3}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

bash -n "$SCRIPT"
"$PYTHON_BIN" -m py_compile "$CHECKER"
grep -q 'bash "$SCRIPT_DIR/park-style-scenario.sh"' "$LAUNCHER"
grep -q 'bash tests/test-park-style-scenario.sh' "$WORKFLOW"
grep -q 'park-neighbourhood.png' "$SCRIPT"
grep -q 'check-park-fill.py' "$SCRIPT"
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
green = Image.new("RGB", (width, height), (12, 12, 14))
draw = ImageDraw.Draw(green)
draw.rectangle((120, 500, 960, 2050), fill=(31, 91, 58))
for x in range(140, 950, 55):
    draw.line((x, 500, x - 100, 2050), fill=(39, 45, 52), width=3)
green.save(root / "park-green.png")
Image.new("RGB", (width, height), (12, 12, 14)).save(root / "park-not-green.png")
PY

"$PYTHON_BIN" "$CHECKER" "$TMP/park-green.png" > "$TMP/positive.json"
if "$PYTHON_BIN" "$CHECKER" "$TMP/park-not-green.png" > "$TMP/negative.json" 2>&1; then
  echo "Expected an uncoloured park screenshot to fail." >&2
  exit 1
fi

cat > "$TMP/bin/adb" <<'ADB'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" == "-s" ]]; then shift 2; fi
printf '%s\n' "$*" >> "$MOCK_ADB_LOG"
case "${1:-}" in
  shell) exit 0 ;;
  exec-out) cat "$MOCK_PARK_SCREENSHOT" ;;
esac
ADB
chmod +x "$TMP/bin/adb"
export PATH="$TMP/bin:$PATH"
export ADB_BIN=adb EXPECTED_PACKAGE="com.example.nav" ANDROID_SERIAL="emulator-5554"
export SCREENSHOT_PYTHON="$PYTHON_BIN"
export MOCK_ADB_LOG="$TMP/adb.log"
export MOCK_PARK_SCREENSHOT="$TMP/park-green.png"

EVIDENCE_DIR="$TMP/evidence" PARK_MAP_READY_SECONDS=0 PARK_TILE_SETTLE_SECONDS=0 PARK_DOUBLE_TAPS=2 bash "$SCRIPT"
grep -q 'shell input swipe' "$MOCK_ADB_LOG"
test "$(grep -c 'shell input tap' "$MOCK_ADB_LOG")" -eq 4
"$PYTHON_BIN" - "$TMP/evidence/junit-park.xml" <<'PYXML'
import sys
import xml.etree.ElementTree as ET
suite = ET.parse(sys.argv[1]).getroot()
assert suite.attrib["tests"] == "2", suite.attrib
assert suite.attrib["failures"] == "0", suite.attrib
PYXML

echo "Park-fill visual checker and emulator scenario regression tests passed."
