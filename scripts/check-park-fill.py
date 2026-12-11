#!/usr/bin/env python3
"""Check that park-related map polygons are rendered in the approved dark green."""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

from PIL import Image


TARGET = (31, 91, 58)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path)
    parser.add_argument("--min-green-pixels", type=int, default=300)
    args = parser.parse_args()
    try:
        image = Image.open(args.image).convert("RGB")
    except Exception as exc:
        print(json.dumps({"ok": False, "error": f"Unable to read screenshot: {exc}"}))
        return 2

    width, height = image.size
    # Ignore status/search chrome and the bottom navigation bar. The remainder
    # is the geographic map viewport.
    top, bottom = int(height * 0.11), int(height * 0.95)
    matched = 0
    close_to_target = 0
    for y in range(top, bottom):
        for x in range(width):
            red, green, blue = image.getpixel((x, y))
            if green - red >= 24 and green - blue >= 8 and 40 <= green <= 145:
                matched += 1
            if (
                abs(red - TARGET[0]) <= 24
                and abs(green - TARGET[1]) <= 28
                and abs(blue - TARGET[2]) <= 24
            ):
                close_to_target += 1

    ratio = matched / max(width * (bottom - top), 1)
    ok = close_to_target >= args.min_green_pixels
    print(json.dumps({
        "ok": ok,
        "image": str(args.image),
        "screen": {"width": width, "height": height},
        "target_rgb": TARGET,
        "green_hue_pixels": matched,
        "green_hue_ratio": round(ratio, 6),
        "pixels_near_approved_park_fill": close_to_target,
        "minimum_required": args.min_green_pixels,
    }, sort_keys=True))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
