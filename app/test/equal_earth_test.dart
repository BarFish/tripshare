import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/map/equal_earth.dart';

/// Map area ÷ globe area of the 1°×1° patch whose corner is (lon, lat).
/// Each edge is split into 10 points, because on the map the edges bend.
double areaRatio(double lon, double lat) {
  const n = 10;
  final corners = [
    for (var i = 0; i < n; i++) (lon + i / n, lat),
    for (var i = 0; i < n; i++) (lon + 1, lat + i / n),
    for (var i = 0; i < n; i++) (lon + 1 - i / n, lat + 1),
    for (var i = 0; i < n; i++) (lon, lat + 1 - i / n),
  ];
  final points = [for (final (x, y) in corners) EqualEarth.project(x, y)];
  var twice = 0.0; // the shoelace formula
  for (var i = 0; i < points.length; i++) {
    final a = points[i];
    final b = points[(i + 1) % points.length];
    twice += a.dx * b.dy - b.dx * a.dy;
  }
  final mapArea = twice.abs() / 2;
  // On a globe of radius 1: Δλ × (sin φ2 − sin φ1).
  double rad(double degrees) => degrees * math.pi / 180;
  final globeArea = rad(1) * (math.sin(rad(lat + 1)) - math.sin(rad(lat)));
  return mapArea / globeArea;
}

void main() {
  test('(0, 0) is the middle of the map', () {
    expect(EqualEarth.project(0, 0), Offset.zero);
  });

  test('the edges: x ±2.70663 at the equator, y ±1.31736 at the poles', () {
    expect(EqualEarth.project(180, 0).dx, closeTo(2.70663, 1e-5));
    expect(EqualEarth.project(-180, 0).dx, closeTo(-2.70663, 1e-5));
    // y grows downwards: the north pole is at the top.
    expect(EqualEarth.project(0, 90).dy, closeTo(-1.31736, 1e-5));
    expect(EqualEarth.project(0, -90).dy, closeTo(1.31736, 1e-5));
  });

  test('bounds hold the whole map', () {
    final b = EqualEarth.bounds;
    expect(b.left, closeTo(-2.70663, 1e-5));
    expect(b.right, closeTo(2.70663, 1e-5));
    expect(b.top, closeTo(-1.31736, 1e-5));
    expect(b.bottom, closeTo(1.31736, 1e-5));
  });

  test('symmetric: west is the mirror of east, south of north', () {
    final p = EqualEarth.project(30, 45);
    expect(EqualEarth.project(-30, 45).dx, closeTo(-p.dx, 1e-12));
    expect(EqualEarth.project(30, -45).dy, closeTo(-p.dy, 1e-12));
  });

  test('the sides are curved: 180° is nearer the middle at 60° north', () {
    expect(
      EqualEarth.project(180, 60).dx,
      lessThan(EqualEarth.project(180, 0).dx),
    );
  });

  test('north is up and east is right', () {
    final telAviv = EqualEarth.project(34.78, 32.08);
    final paris = EqualEarth.project(2.35, 48.86);
    expect(paris.dy, lessThan(telAviv.dy)); // Paris is further north
    expect(paris.dx, lessThan(telAviv.dx)); // and further west
  });

  // The reason we chose it: a country's size on the map is its real size.
  for (final (lon, lat) in [
    (0.0, 0.0),
    (100.0, 30.0),
    (-170.0, 60.0),
    (40.0, -80.0),
    (178.0, 88.0),
  ]) {
    test('equal-area: the patch at ($lon, $lat) keeps its size', () {
      expect(areaRatio(lon, lat), closeTo(1.0, 1e-3));
    });
  }
}
