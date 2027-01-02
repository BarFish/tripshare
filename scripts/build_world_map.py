"""Build the app's world map file (app/assets/map/world.json).

Run once, by hand; the app never downloads map data. Python standard
library only.

Source: Natural Earth 1:50m Admin 0 Countries, version 5.1.2 (public
domain, https://www.naturalearthdata.com). Download it first:

    curl -L -o ne_50m_admin_0_countries.geojson https://raw.githubusercontent.com/nvkelso/natural-earth-vector/v5.1.2/geojson/ne_50m_admin_0_countries.geojson

Then:

    python scripts/build_world_map.py ne_50m_admin_0_countries.geojson

The output, with lon/lat in degrees (the app projects them):

    {"source": "...", "countries": [
      {"code": "FR", "name": "France", "label": [2.552, 46.696],
       "polygons": [[[lon, lat, lon, lat, ...], [hole...]], ...]}]}

A polygon is a list of rings: the outline first, then its holes
(e.g. Lesotho inside South Africa). A ring is a flat list of numbers.
"""

import argparse
import json
import math
from pathlib import Path

SOURCE = "Natural Earth 1:50m Admin 0 Countries v5.1.2 (public domain)"
DEFAULT_OUTPUT = Path(__file__).resolve().parent.parent / "app/assets/map/world.json"

# Douglas-Peucker tolerance in degrees: a point closer than this to the
# simplified line is dropped. 0.03 degrees is about 3 km, less than a
# pixel even at 8x zoom on a phone.
TOLERANCE = 0.03
# 3 decimals = about 100 m.
DECIMALS = 3


def point_line_distance(p, a, b) -> float:
    """Distance from point p to the segment a-b (all (lon, lat) pairs)."""
    (px, py), (ax, ay), (bx, by) = p, a, b
    dx, dy = bx - ax, by - ay
    length2 = dx * dx + dy * dy
    if length2 == 0:  # a == b, e.g. the first and last point of a ring
        return math.hypot(px - ax, py - ay)
    # Where p falls along a-b, kept inside the segment (0..1).
    t = max(0.0, min(1.0, ((px - ax) * dx + (py - ay) * dy) / length2))
    return math.hypot(px - (ax + t * dx), py - (ay + t * dy))


def simplify(points: list, tolerance: float) -> list:
    """Douglas-Peucker: keep the first and last point, find the point
    farthest from the line between them. If it is farther than the
    tolerance, keep it and do the same on both halves; otherwise drop
    everything in between. Written with a stack instead of recursion.
    """
    if len(points) < 3:
        return list(points)
    keep = [False] * len(points)
    keep[0] = keep[-1] = True
    stack = [(0, len(points) - 1)]
    while stack:
        start, end = stack.pop()
        farthest, index = 0.0, None
        for i in range(start + 1, end):
            distance = point_line_distance(points[i], points[start], points[end])
            if distance > farthest:
                farthest, index = distance, i
        if index is not None and farthest > tolerance:
            keep[index] = True
            stack.append((start, index))
            stack.append((index, end))
    return [p for p, kept in zip(points, keep) if kept]


def round_ring(points: list) -> list:
    """Round to DECIMALS and drop a point equal to the one before it."""
    result = []
    for lon, lat in points:
        p = (round(lon, DECIMALS), round(lat, DECIMALS))
        if not result or result[-1] != p:
            result.append(p)
    return result


def is_ring(points: list) -> bool:
    """A closed ring needs 3 different points + the closing one."""
    return len(points) >= 4


def ring_area(points: list) -> float:
    """Size in square degrees (shoelace formula), only to find the
    largest ring; the sign is dropped."""
    total = 0.0
    for (x1, y1), (x2, y2) in zip(points, points[1:]):
        total += x1 * y2 - x2 * y1
    return abs(total) / 2


def flat(points: list) -> list:
    """[(lon, lat), ...] -> [lon, lat, ...]; 12.0 is written as 12."""
    return [int(v) if v == int(v) else v for p in points for v in p]


def build_polygons(polygons: list) -> list:
    """Simplify every ring. A ring too small to stay a ring is dropped
    (an outline takes its holes with it), except the largest outline:
    every country keeps at least one shape, even the Vatican."""
    outlines = [p[0] for p in polygons]
    largest = max(range(len(outlines)), key=lambda i: ring_area(outlines[i]))

    result = []
    for i, polygon in enumerate(polygons):
        outline = round_ring(simplify(polygon[0], TOLERANCE))
        if not is_ring(outline):
            if i != largest:
                continue
            outline = round_ring(polygon[0])  # tiny: keep it as it is
        rings = [flat(outline)]
        for hole in polygon[1:]:
            hole = round_ring(simplify(hole, TOLERANCE))
            if is_ring(hole):
                rings.append(flat(hole))
        result.append(rings)
    return result


def country_code(properties: dict):
    """ISO_A2_EH, not ISO_A2: ISO_A2 is -99 for France and Norway.
    -99 (no code, e.g. Somaliland) -> None: drawn, but never counted."""
    code = properties["ISO_A2_EH"]
    return None if code == "-99" else code


def polygons_of(geometry: dict) -> list:
    """A Polygon is one polygon; a MultiPolygon is a list of them."""
    if geometry["type"] == "Polygon":
        return [geometry["coordinates"]]
    return geometry["coordinates"]


def build(features: list) -> list:
    """One entry per country code. Features with the same code are
    merged (Australia + 2 small Australian territories), and keep the
    name and label of the largest."""
    groups = {}
    for feature in features:
        properties = feature["properties"]
        code = country_code(properties)
        # Features without a code are never merged with each other.
        key = code if code is not None else "no-code:" + properties["NAME"]
        polygons = polygons_of(feature["geometry"])
        area = sum(ring_area(p[0]) for p in polygons)
        groups.setdefault(key, []).append((area, properties, polygons))

    countries = []
    for parts in groups.values():
        _, main, _ = max(parts, key=lambda part: part[0])
        polygons = [p for _, _, part_polygons in parts for p in part_polygons]
        countries.append({
            "code": country_code(main),
            "name": main["NAME"],
            "label": [round(main["LABEL_X"], DECIMALS), round(main["LABEL_Y"], DECIMALS)],
            "polygons": build_polygons(polygons),
        })
    countries.sort(key=lambda c: c["name"])
    return countries


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("geojson", type=Path, help="ne_50m_admin_0_countries.geojson")
    parser.add_argument("output", type=Path, nargs="?", default=DEFAULT_OUTPUT)
    args = parser.parse_args()

    features = json.loads(args.geojson.read_text(encoding="utf-8"))["features"]
    countries = build(features)
    text = json.dumps(
        {"source": SOURCE, "countries": countries},
        ensure_ascii=False,
        separators=(",", ":"),  # no spaces: a smaller file
    )
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(text, encoding="utf-8")

    points = sum(len(r) // 2 for c in countries for p in c["polygons"] for r in p)
    print(f"{len(countries)} countries, {points} points, "
          f"{args.output.stat().st_size / 1024:.0f} KB -> {args.output}")


if __name__ == "__main__":
    main()
