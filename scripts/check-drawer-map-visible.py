#!/usr/bin/env python3
"""Verify that the exposed map strip remains visibly rendered beside the open drawer."""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path
from PIL import Image, ImageStat


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("screenshot", type=Path)
    parser.add_argument("--map-left-fraction", type=float, default=0.82)
    parser.add_argument("--minimum-bright-pixel-fraction", type=float, default=0.005)
    parser.add_argument("--minimum-standard-deviation", type=float, default=2.5)
    parser.add_argument("--expected-height-width-ratio", type=float, default=2340 / 1080)
    parser.add_argument("--aspect-ratio-tolerance", type=float, default=0.02)
    args = parser.parse_args()
    try:
        image = Image.open(args.screenshot).convert("RGB")
    except Exception as exc:
        print(json.dumps({"ok": False, "error": f"Unable to read screenshot: {exc}"}))
        return 2

    width, height = image.size
    if not 0.5 <= args.map_left_fraction < 1:
        print(json.dumps({"ok": False, "error": "map-left-fraction must be in [0.5, 1)"}))
        return 2

    # Ignore the system status/navigation bars and inspect only the exposed
    # right-hand map strip outside the drawer's nominal 82% width.
    left = int(width * args.map_left_fraction)
    top, bottom = int(height * 0.06), int(height * 0.94)
    crop = image.crop((left, top, width, bottom))
    pixels = list(crop.getdata())
    bright = sum(1 for pixel in pixels if max(pixel) >= 22)
    bright_fraction = bright / max(len(pixels), 1)
    standard_deviation = sum(ImageStat.Stat(crop).stddev) / 3
    actual_ratio = height / width
    aspect_ok = abs(actual_ratio - args.expected_height_width_ratio) <= args.aspect_ratio_tolerance
    ok = (
        crop.width >= 24
        and bright_fraction >= args.minimum_bright_pixel_fraction
        and standard_deviation >= args.minimum_standard_deviation
        and aspect_ok
    )
    print(json.dumps({
        "ok": ok,
        "screen": {"width": width, "height": height, "height_width_ratio": round(actual_ratio, 4)},
        "expected_height_width_ratio": args.expected_height_width_ratio,
        "aspect_ratio_tolerance": args.aspect_ratio_tolerance,
        "aspect_ratio_ok": aspect_ok,
        "map_strip": {"left": left, "width": crop.width, "top": top, "height": crop.height},
        "bright_pixel_fraction": round(bright_fraction, 4),
        "mean_channel_standard_deviation": round(standard_deviation, 3),
        "minimum_bright_pixel_fraction": args.minimum_bright_pixel_fraction,
        "minimum_standard_deviation": args.minimum_standard_deviation,
    }, sort_keys=True))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
