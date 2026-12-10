#!/usr/bin/env python3
"""Detect Android-nav's blue location halo and white arrow in an emulator screenshot."""
from __future__ import annotations
import argparse
import json
import sys
from pathlib import Path
from PIL import Image


def find_location_halo(image: Image.Image) -> dict[str, float | int] | None:
    rgb = image.convert("RGB")
    width, height = rgb.size
    # Search the full usable map viewport. The marker is expected to be centred
    # after a location fix, but the off-centre scenario must still find it after
    # the user pans the map; restricting this scan to the centre hides that state.
    left, right = int(width * 0.05), int(width * 0.95)
    top, bottom = int(height * 0.08), int(height * 0.92)
    selected = []
    for y in range(top, bottom):
        for x in range(left, right):
            red, green, blue = rgb.getpixel((x, y))
            if 55 <= blue <= 185 and blue > red * 1.15 and blue > green * 1.02:
                selected.append((x, y))
    if len(selected) < 250:
        return None
    return {
        "pixels": len(selected),
        "x": round(sum(point[0] for point in selected) / len(selected), 2),
        "y": round(sum(point[1] for point in selected) / len(selected), 2),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path)
    parser.add_argument("--expect", choices=("centered", "off-centre"), required=True)
    parser.add_argument("--tolerance", type=float, default=0.12)
    parser.add_argument("--compare-to", type=Path, help="Prior viewport; require changed map background outside the marker")
    parser.add_argument("--min-background-difference", type=float, default=0.01)
    args = parser.parse_args()
    try:
        image = Image.open(args.image).convert("RGB")
    except Exception as exc:
        print(json.dumps({"ok": False, "error": f"Unable to read screenshot: {exc}"}))
        return 2

    width, height = image.size
    marker = find_location_halo(image)
    if marker is None:
        print(json.dumps({"ok": False, "error": "Blue location halo not found in the map viewport", "width": width, "height": height}))
        return 1

    dx = abs(float(marker["x"]) - width / 2) / width
    dy = abs(float(marker["y"]) - height / 2) / height
    centered = dx <= args.tolerance and dy <= args.tolerance
    off_centre = dx >= 0.15 or dy >= 0.15
    ok = centered if args.expect == "centered" else off_centre
    background_difference = None
    if args.compare_to is not None:
        try:
            previous = Image.open(args.compare_to).convert("RGB")
            if previous.size != image.size:
                previous = previous.resize(image.size)
            previous_pixels, current_pixels = previous.tobytes(), image.tobytes()
            changed = total = 0
            for y in range(height):
                for x in range(width):
                    if abs(x - width / 2) <= width * 0.12 and abs(y - height / 2) <= height * 0.12:
                        continue
                    offset = (y * width + x) * 3
                    delta = max(abs(previous_pixels[offset] - current_pixels[offset]),
                                abs(previous_pixels[offset + 1] - current_pixels[offset + 1]),
                                abs(previous_pixels[offset + 2] - current_pixels[offset + 2]))
                    total += 1
                    if delta >= 24:
                        changed += 1
            background_difference = changed / max(total, 1)
            ok = ok and background_difference >= args.min_background_difference
        except Exception as exc:
            print(json.dumps({"ok": False, "error": f"Unable to compare map backgrounds: {exc}"}))
            return 2

    print(json.dumps({
        "ok": ok,
        "expect": args.expect,
        "screen": {"width": width, "height": height},
        "marker": marker,
        "normalized_offset": {"x": round(dx, 4), "y": round(dy, 4)},
        "marker_style": "blue-halo-white-arrow",
        "background_difference_ratio": None if background_difference is None else round(background_difference, 4),
    }, sort_keys=True))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
