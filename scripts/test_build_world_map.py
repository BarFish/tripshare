"""Tests for build_world_map.py. Run from the repo root:

    python -m pytest scripts -q
"""

import pytest

from build_world_map import (
    TOLERANCE,
    build,
    build_polygons,
    country_code,
    flat,
    point_line_distance,
    round_ring,
    simplify,
)


def square(x1, y1, x2, y2):
    """A closed ring, as GeoJSON has it: [[lon, lat], ...]."""
    return [[x1, y1], [x2, y1], [x2, y2], [x1, y2], [x1, y1]]


def feature(name, code, ring, label=(0, 0)):
    return {
        "properties": {"NAME": name, "ISO_A2_EH": code,
                       "LABEL_X": label[0], "LABEL_Y": label[1]},
        "geometry": {"type": "Polygon", "coordinates": [ring]},
    }


# ---------- distance and Douglas-Peucker ----------


def test_distance_to_the_middle_of_a_segment():
    assert point_line_distance((5, 3), (0, 0), (10, 0)) == 3


def test_distance_past_the_end_is_to_the_end_point():
    assert point_line_distance((13, 4), (0, 0), (10, 0)) == 5  # 3-4-5


def test_distance_to_a_zero_length_segment():
    assert point_line_distance((3, 4), (0, 0), (0, 0)) == 5


def test_points_on_a_straight_line_are_dropped():
    line = [(0, 0), (1, 0.001), (2, 0), (3, -0.001), (4, 0)]
    assert simplify(line, 0.01) == [(0, 0), (4, 0)]


def test_a_corner_is_kept():
    corner = [(0, 0), (5, 0), (5, 5)]
    assert simplify(corner, 0.01) == corner


def test_a_bump_smaller_than_the_tolerance_is_dropped():
    bump = [(0, 0), (5, TOLERANCE / 2), (10, 0)]
    assert simplify(bump, TOLERANCE) == [(0, 0), (10, 0)]


def test_a_closed_ring_keeps_its_shape():
    ring = [(0, 0), (5, 0), (10, 0), (10, 10), (0, 10), (0, 0)]
    assert simplify(ring, 0.01) == [(0, 0), (10, 0), (10, 10), (0, 10), (0, 0)]


# ---------- rounding and output ----------


def test_rounding_drops_repeated_points():
    assert round_ring([(1.00001, 2), (1.00002, 2), (3.5, 4)]) == [(1.0, 2), (3.5, 4)]


def test_whole_numbers_are_written_without_dot_zero():
    assert flat([(12.0, -3.5), (0.0, 7.25)]) == [12, -3.5, 0, 7.25]


# ---------- polygons and countries ----------


def test_a_tiny_island_is_dropped_but_the_mainland_stays():
    mainland = [square(0, 0, 10, 10)]
    island = [square(20, 20, 20.001, 20.001)]
    polygons = build_polygons([mainland, island])
    assert len(polygons) == 1
    assert polygons[0] == [[0, 0, 10, 0, 10, 10, 0, 10, 0, 0]]


def test_a_tiny_country_keeps_its_only_shape():
    vatican = [square(12.445, 41.9, 12.458, 41.907)]
    polygons = build_polygons([vatican])
    assert len(polygons) == 1
    assert len(polygons[0][0]) >= 8  # still a ring: at least 4 points


def test_a_hole_is_kept_and_a_tiny_hole_is_dropped():
    with_hole = [square(0, 0, 10, 10), square(4, 4, 6, 6)]
    with_tiny_hole = [square(0, 0, 10, 10), square(4, 4, 4.001, 4.001)]
    assert len(build_polygons([with_hole])[0]) == 2
    assert len(build_polygons([with_tiny_hole])[0]) == 1


@pytest.mark.parametrize("code, expected", [("FR", "FR"), ("-99", None)])
def test_country_code(code, expected):
    assert country_code({"ISO_A2_EH": code}) == expected


def test_same_code_is_merged_with_the_name_of_the_largest():
    countries = build([
        feature("Ashmore and Cartier Is.", "AU", square(123, -12, 123.5, -12.5)),
        feature("Australia", "AU", square(113, -39, 153, -11), label=(134, -24)),
    ])
    assert len(countries) == 1
    assert countries[0]["name"] == "Australia"
    assert countries[0]["label"] == [134, -24]
    assert len(countries[0]["polygons"]) == 2


def test_places_without_a_code_are_not_merged():
    countries = build([
        feature("Somaliland", "-99", square(43, 8, 48, 11)),
        feature("N. Cyprus", "-99", square(33, 35, 34, 35.5)),
    ])
    assert [c["name"] for c in countries] == ["N. Cyprus", "Somaliland"]
    assert all(c["code"] is None for c in countries)
