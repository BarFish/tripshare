import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'equal_earth.dart';

/// One country of the map, already projected (Equal Earth, radius 1).
class MapCountry {
  /// ISO 3166-1 alpha-2 (e.g. "FR"), the same codes as the server's
  /// visited_countries. Null for the 3 places with none (e.g. Somaliland):
  /// drawn as land, but never counted or lit.
  final String? code;
  final String name;

  /// Where the name is written when zoomed in.
  final Offset label;

  /// All its shapes. Even-odd fill: a ring inside another is a hole
  /// (e.g. Lesotho inside South Africa).
  final Path path;

  /// The box around its biggest shape (mainland France, not French
  /// Guiana), in map coordinates: the name is written only if it fits.
  final Rect mainBounds;

  const MapCountry({
    required this.code,
    required this.name,
    required this.label,
    required this.path,
    required this.mainBounds,
  });
}

/// The world map of assets/map/world.json (made by
/// scripts/build_world_map.py from Natural Earth, public domain).
class WorldMapData {
  static const String assetPath = 'assets/map/world.json';

  final List<MapCountry> countries;

  /// The countries that have a code, by code.
  final Map<String, MapCountry> byCode;

  WorldMapData(List<MapCountry> countries)
    : countries = List.unmodifiable(countries),
      byCode = Map.unmodifiable({
        for (final country in countries)
          if (country.code != null) country.code!: country,
      });

  /// All the land as one path, so the painter draws it in one call.
  late final Path land = () {
    final all = Path()..fillType = PathFillType.evenOdd;
    for (final country in countries) {
      all.addPath(country.path, Offset.zero);
    }
    return all;
  }();

  /// The biggest countries first: when two names would overlap, the
  /// bigger country's name is the one written.
  late final List<MapCountry> largestFirst = List.unmodifiable(
    [...countries]
      ..sort((a, b) => _area(b.mainBounds).compareTo(_area(a.mainBounds))),
  );

  static double _area(Rect r) => r.width * r.height;

  /// Reads the bundled file. Use [worldMapProvider], which does it once.
  static Future<WorldMapData> load(AssetBundle bundle) async =>
      WorldMapData.fromJson(jsonDecode(await bundle.loadString(assetPath)));

  /// Throws [FormatException] if the file isn't what the script writes.
  factory WorldMapData.fromJson(Object? json) {
    if (json is! Map<String, dynamic> || json['countries'] is! List) {
      throw const FormatException('World map: no countries list');
    }
    return WorldMapData([
      for (final country in json['countries'] as List) _country(country),
    ]);
  }

  static final RegExp _codePattern = RegExp(r'^[A-Z]{2}$');

  static MapCountry _country(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('World map: a country is not an object');
    }
    final code = json['code'];
    final name = json['name'];
    final label = json['label'];
    final polygons = json['polygons'];
    if (code != null && (code is! String || !_codePattern.hasMatch(code))) {
      throw FormatException('World map: bad code $code');
    }
    if (name is! String ||
        label is! List ||
        label.length != 2 ||
        label.any((v) => v is! num) ||
        polygons is! List) {
      throw FormatException('World map: bad country $name');
    }

    final path = Path()..fillType = PathFillType.evenOdd;
    Rect? mainBounds;
    for (final polygon in polygons) {
      if (polygon is! List || polygon.isEmpty) {
        throw FormatException('World map: bad polygon in $name');
      }
      for (final (i, ring) in polygon.indexed) {
        final box = _addRing(path, ring, name);
        // Ring 0 of a polygon is its outline; the others are holes.
        if (i == 0 && (mainBounds == null || _area(box) > _area(mainBounds))) {
          mainBounds = box;
        }
      }
    }
    if (mainBounds == null) {
      throw FormatException('World map: $name has no shape');
    }
    return MapCountry(
      code: code as String?,
      name: name,
      label: EqualEarth.project(
        (label[0] as num).toDouble(),
        (label[1] as num).toDouble(),
      ),
      path: path,
      mainBounds: mainBounds,
    );
  }

  /// A ring is a flat list [lon, lat, lon, lat, ...], at least 4 points.
  /// Adds it to [path] and returns the box around it.
  static Rect _addRing(Path path, Object? ring, String name) {
    if (ring is! List ||
        ring.length < 8 ||
        ring.length.isOdd ||
        ring.any((v) => v is! num)) {
      throw FormatException('World map: bad ring in $name');
    }
    var (left, top, right, bottom) = (
      double.infinity,
      double.infinity,
      double.negativeInfinity,
      double.negativeInfinity,
    );
    for (var i = 0; i < ring.length; i += 2) {
      final point = EqualEarth.project(
        (ring[i] as num).toDouble(),
        (ring[i + 1] as num).toDouble(),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
      left = math.min(left, point.dx);
      top = math.min(top, point.dy);
      right = math.max(right, point.dx);
      bottom = math.max(bottom, point.dy);
    }
    path.close();
    return Rect.fromLTRB(left, top, right, bottom);
  }
}

/// The map, loaded the first time it is needed and then kept.
final worldMapProvider = FutureProvider<WorldMapData>(
  (ref) => WorldMapData.load(rootBundle),
);
