import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme.dart';
import 'equal_earth.dart';
import 'world_map_data.dart';

/// The "dark night" map colors.
abstract final class MapColors {
  static const ocean = AppColors.navy; // #0B1220
  static const land = Color(0xFF1F2A44);
  static const border = Color(0xFF2E3B5C);
  static const visited = AppColors.blue; // #1E7BFF
  static const label = Color(0xB3FFFFFF); // white at 70% (0xB3 = 179/255)
}

/// How far the full-page map zooms, and from where names appear.
const double minZoom = 1;
const double maxZoom = 8;
const double labelZoom = 2.5;

/// Map coordinates → screen pixels: the whole map inside [size], as big
/// as it fits and centered (like BoxFit.contain).
Matrix4 fitMatrix(Size size) {
  final map = EqualEarth.bounds;
  final scale = math.min(size.width / map.width, size.height / map.height);
  final dx = (size.width - map.width * scale) / 2 - map.left * scale;
  final dy = (size.height - map.height * scale) / 2 - map.top * scale;
  // x' = scale * x + dx,  y' = scale * y + dy
  return Matrix4.diagonal3Values(scale, scale, 1)..setTranslationRaw(dx, dy, 0);
}

/// The full-page map's zoom and pan ([view], from InteractiveViewer),
/// corrected so no empty ocean shows beside the map. On each axis:
///   the map is longer than the screen → it must cover the whole screen;
///   it is shorter (e.g. its height on a tall phone) → it is centered.
/// Returns null if [view] is already right. The zoom never changes.
Matrix4? keepMapOnScreen(Matrix4 view, Size size) {
  // Where the map is at zoom 1, inside the [size] box.
  final map = MatrixUtils.transformRect(fitMatrix(size), EqualEarth.bounds);
  final scale = view.getMaxScaleOnAxis();
  final moved = view.getTranslation();

  // On screen, a map point p is at scale * p + t (t: the pan).
  double fix(double t, double start, double end, double screen) {
    if ((end - start) * scale <= screen) {
      return (screen - (start + end) * scale) / 2; // centered
    }
    // The map's start edge at or before 0, its end edge at or after screen.
    return t.clamp(screen - end * scale, -start * scale);
  }

  final dx = fix(moved.x, map.left, map.right, size.width);
  final dy = fix(moved.y, map.top, map.bottom, size.height);
  // A tiny float difference is not a change (and would loop forever).
  if ((dx - moved.x).abs() < 1e-6 && (dy - moved.y).abs() < 1e-6) return null;
  return Matrix4.diagonal3Values(scale, scale, 1)..setTranslationRaw(dx, dy, 0);
}

/// The laid-out country names, made once and kept: laying out text is
/// slow, and the map is painted again on every zoom step.
class MapLabelCache {
  static const _style = TextStyle(
    fontFamily: 'Outfit',
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: MapColors.label,
  );

  final Map<String, TextPainter> _texts = {};

  TextPainter textFor(String name) => _texts.putIfAbsent(
    name,
    () => TextPainter(
      text: TextSpan(text: name, style: _style),
      textDirection: TextDirection.ltr,
      // A fixed size on the screen at every zoom.
      textScaler: TextScaler.noScaling,
    )..layout(),
  );

  void dispose() {
    for (final text in _texts.values) {
      text.dispose();
    }
    _texts.clear();
  }
}

/// A name to write: its text and where its top-left corner goes.
typedef PlacedLabel = ({MapCountry country, TextPainter text, Rect rect});

/// The names to write at this [zoom], in screen coordinates:
///  - none below [labelZoom];
///  - only where the name fits inside the country's main shape;
///  - only fully on the screen;
///  - never two overlapping: the bigger country wins.
List<PlacedLabel> placeLabels({
  required WorldMapData map,
  required MapLabelCache labels,
  required Size size,
  required Matrix4 transform,
  required double zoom,
}) {
  if (zoom < labelZoom) return const [];
  final screen = Offset.zero & size;
  final placed = <PlacedLabel>[];

  for (final country in map.largestFirst) {
    final text = labels.textFor(country.name);
    final shape = MatrixUtils.transformRect(transform, country.mainBounds);
    if (shape.width < text.width || shape.height < text.height) continue;

    final rect = Rect.fromCenter(
      center: MatrixUtils.transformPoint(transform, country.label),
      width: text.width,
      height: text.height,
    );
    final onScreen =
        screen.contains(rect.topLeft) && screen.contains(rect.bottomRight);
    if (!onScreen) continue;
    // 4 px of space around each name.
    if (placed.any((other) => other.rect.inflate(4).overlaps(rect))) continue;

    placed.add((country: country, text: text, rect: rect));
  }
  return placed;
}

/// Draws the map: ocean, land, the visited countries with a glow,
/// borders, and (when zoomed in) the names.
class WorldMapPainter extends CustomPainter {
  final WorldMapData map;

  /// ISO codes of the countries to light. Unknown codes are ignored.
  final Set<String> visited;

  /// The zoom and pan of the full-page map (InteractiveViewer's
  /// controller). Null on the profile card: the whole map, no names.
  final ValueListenable<Matrix4>? zoomPan;

  /// Null = no names.
  final MapLabelCache? labels;

  WorldMapPainter({
    required this.map,
    required this.visited,
    this.zoomPan,
    this.labels,
  }) : super(repaint: zoomPan); // paint again on every zoom/pan change

  /// The glow: blue at 60%, blurred by 6 px around the country.
  static const double glowBlur = 6;
  static final Color glowColor = MapColors.visited.withValues(alpha: 0.6);

  @override
  void paint(Canvas canvas, Size size) {
    final screen = Offset.zero & size;
    canvas.clipRect(screen); // a zoomed map stays inside its box
    canvas.drawRect(screen, Paint()..color = MapColors.ocean);

    final view = zoomPan?.value ?? Matrix4.identity();
    final transform = view.multiplied(fitMatrix(size));
    final scale = transform.getMaxScaleOnAxis(); // screen px per map unit

    // 1. All the land, in map coordinates (the canvas does the math).
    canvas.save();
    canvas.transform(transform.storage);
    canvas.drawPath(map.land, Paint()..color = MapColors.land);
    canvas.restore();

    // 2. The visited countries, in screen coordinates, so the blur is
    //    6 px at every zoom. First the blurred glow, then the fill.
    final lit = Path()..fillType = PathFillType.evenOdd;
    var anyLit = false;
    for (final code in visited) {
      final country = map.byCode[code];
      if (country != null) {
        lit.addPath(country.path, Offset.zero, matrix4: transform.storage);
        anyLit = true;
      }
    }
    if (anyLit) {
      canvas.drawPath(
        lit,
        Paint()
          ..color = glowColor
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, glowBlur),
      );
      canvas.drawPath(lit, Paint()..color = MapColors.visited);
    }

    // 3. The borders over everything, 0.5 px wide at every zoom.
    canvas.save();
    canvas.transform(transform.storage);
    canvas.drawPath(
      map.land,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.5 / scale
        ..color = MapColors.border,
    );
    canvas.restore();

    // 4. The names, in screen coordinates: a fixed text size.
    final cache = labels;
    if (cache != null) {
      for (final label in placeLabels(
        map: map,
        labels: cache,
        size: size,
        transform: transform,
        zoom: view.getMaxScaleOnAxis(),
      )) {
        label.text.paint(canvas, label.rect.topLeft);
      }
    }
  }

  @override
  bool shouldRepaint(WorldMapPainter old) =>
      old.map != map ||
      !setEquals(old.visited, visited) ||
      old.zoomPan != zoomPan ||
      old.labels != labels;
}
