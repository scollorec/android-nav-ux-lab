#!/usr/bin/env python3
"""Validate the Stitch route gradient in a captured production-app screenshot."""
from __future__ import annotations

import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageStat

TARGETS = {
    "electric_blue_start": (62, 106, 225),
    "periwinkle_mid": (180, 196, 255),
    "pale_destination": (219, 225, 255),
}
CHANNEL_TOLERANCE = 32
MIN_PIXELS_PER_STOP = 24


def near_colour_count(image: Image.Image, target: tuple[int, int, int]) -> int:
    target_image = Image.new("RGB", image.size, target)
    difference = ImageChops.difference(image, target_image)
    red, green, blue = difference.split()

    masks = []
    for channel in (red, green, blue):
        mask = channel.point(
            lambda value: 255 if value <= CHANNEL_TOLERANCE else 0
        )
        masks.append(mask)

    combined = ImageChops.multiply(
        ImageChops.multiply(masks[0], masks[1]), masks[2]
    )
    return int(ImageStat.Stat(combined).sum[0] / 255)


def main() -> int:
    if len(sys.argv) != 2:
        print("Usage: check-route-gradient.py screenshot.png", file=sys.stderr)
        return 2

    path = Path(sys.argv[1])
    if not path.is_file():
        print(json.dumps({"ok": False, "error": "Screenshot file not found"}))
        return 1

    with Image.open(path) as original:
        image = original.convert("RGB")
        width, height = image.size
        # Exclude status/search controls and the lower route summary card.
        top = int(height * 0.10)
        bottom = int(height * 0.79)
        viewport = image.crop((0, top, width, bottom))

    counts = {
        name: near_colour_count(viewport, colour)
        for name, colour in TARGETS.items()
    }
    passed = all(count >= MIN_PIXELS_PER_STOP for count in counts.values())
    report = {
        "ok": passed,
        "image": str(path),
        "dimensions": [width, height],
        "map_crop_y": [top, bottom],
        "target_rgb_counts": counts,
        "minimum_pixels_per_stop": MIN_PIXELS_PER_STOP,
        "channel_tolerance": CHANNEL_TOLERANCE,
    }
    print(json.dumps(report, indent=2))
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
