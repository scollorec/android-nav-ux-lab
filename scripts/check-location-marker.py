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


def _inside_marker_mask(x: int, y: int, markers: list[dict[str, float | int]], width: int, height: int) -> bool:
    # Exclude the current and previous halo/arrow footprint. This lets a follow
    # state comparison measure map movement, not the marker itself.
    rx, ry = max(72, int(width * 0.075)), max(90, int(height * 0.06))
    for marker in markers:
        if abs(x - float(marker["x"])) <= rx and abs(y - float(marker["y"])) <= ry:
            return True
    return False


def compare_background(previous: Image.Image, current: Image.Image) -> float:
    if previous.size != current.size:
        previous = previous.resize(current.size)
    width, height = current.size
    previous_pixels, current_pixels = previous.convert("RGB").tobytes(), current.convert("RGB").tobytes()
    markers = [
        marker for marker in (
            find_location_halo(previous),
            find_location_halo(current),
        ) if marker is not None
    ]
    changed = total = 0
    for y in range(height):
        for x in range(width):
            # Mask the common centred marker region as well as both measured
            # marker locations; all remaining pixels represent the map/UI.
            if (
                abs(x - width / 2) <= width * 0.12
                and abs(y - height / 2) <= height * 0.12
            ) or _inside_marker_mask(x, y, markers, width, height):
                continue
            offset = (y * width + x) * 3
            delta = max(
                abs(previous_pixels[offset] - current_pixels[offset]),
                abs(previous_pixels[offset + 1] - current_pixels[offset + 1]),
                abs(previous_pixels[offset + 2] - current_pixels[offset + 2]),
            )
            total += 1
            if delta >= 24:
                changed += 1
    return changed / max(total, 1)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("image", type=Path)
    parser.add_argument("--expect", choices=("centered", "off-centre"), required=True)
    parser.add_argument("--tolerance", type=float, default=0.12)
    parser.add_argument("--compare-to", type=Path, help="Prior viewport used to measure map-background movement")
    parser.add_argument("--min-background-difference", type=float, default=0.01)
    parser.add_argument(
        "--max-background-difference",
        type=float,
        help="Maximum map-background change; use after a manual pan to prove a new GPS fix did not move the camera",
    )
    parser.add_argument("--marker-must-move-from", type=Path, help="Prior screenshot; require the detected GPS marker to move")
    parser.add_argument("--min-marker-displacement", type=float, default=0.015)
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
    marker_displacement = None
    if args.marker_must_move_from is not None:
        try:
            previous_marker_image = Image.open(args.marker_must_move_from).convert("RGB")
            previous_marker = find_location_halo(previous_marker_image)
            if previous_marker is None:
                raise ValueError("Prior screenshot has no detectable location marker")
            if previous_marker_image.size != image.size:
                previous_marker_image = previous_marker_image.resize(image.size)
            marker_displacement = (
                ((float(marker["x"]) - float(previous_marker["x"])) ** 2
                 + (float(marker["y"]) - float(previous_marker["y"])) ** 2) ** 0.5
            ) / width
            ok = ok and marker_displacement >= args.min_marker_displacement
        except Exception as exc:
            print(json.dumps({"ok": False, "error": f"Unable to compare GPS marker positions: {exc}"}))
            return 2
    background_difference = None
    if args.compare_to is not None:
        try:
            previous = Image.open(args.compare_to).convert("RGB")
            background_difference = compare_background(previous, image)
            ok = ok and background_difference >= args.min_background_difference
            if args.max_background_difference is not None:
                ok = ok and background_difference <= args.max_background_difference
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
        "background_difference_min": args.min_background_difference,
        "background_difference_max": args.max_background_difference,
        "marker_displacement_ratio": None if marker_displacement is None else round(marker_displacement, 4),
        "minimum_marker_displacement_ratio": args.min_marker_displacement if args.marker_must_move_from is not None else None,
    }, sort_keys=True))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
