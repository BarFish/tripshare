import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/map/equal_earth.dart';
import 'package:tripshare/map/world_map_data.dart';

/// A square ring from (lon1, lat1) to (lon2, lat2), as the script writes it.
List<num> square(num lon1, num lat1, num lon2, num lat2) => [
  lon1, lat1, lon2, lat1, lon2, lat2, lon1, lat2, lon1, lat1, //
];

Map<String, dynamic> country({
  Object? code = 'AA',
  Object? name = 'Aland',
  Object? label = const [5, 5],
  Object? polygons,
}) => {
  'code': code,
  'name': name,
  'label': label,
  'polygons':
      polygons ??
      [
        [square(0, 0, 10, 10), square(4, 4, 6, 6)], // a square with a hole
      ],
};

Map<String, dynamic> doc(List<Object?> countries) => {
  'source': 'test',
  'countries': countries,
};

void main() {
  group('fromJson', () {
    test('a country: its code, name, projected label and shape', () {
      final map = WorldMapData.fromJson(doc([country()]));
      final aland = map.byCode['AA']!;

      expect(aland.name, 'Aland');
      expect(aland.label, EqualEarth.project(5, 5));
      expect(aland.path.contains(EqualEarth.project(2, 2)), isTrue);
      expect(aland.path.contains(EqualEarth.project(20, 20)), isFalse);
    });

    test('a ring inside the outline is a hole', () {
      final aland = WorldMapData.fromJson(doc([country()])).byCode['AA']!;
      expect(aland.path.contains(EqualEarth.project(5, 5)), isFalse);
    });

    test('a country without a code is drawn but not in byCode', () {
      final map = WorldMapData.fromJson(doc([country(code: null)]));
      expect(map.countries.single.code, isNull);
      expect(map.byCode, isEmpty);
    });

    test('the lists can not be changed from outside', () {
      final map = WorldMapData.fromJson(doc([country()]));
      expect(() => map.countries.clear(), throwsUnsupportedError);
      expect(() => map.byCode.clear(), throwsUnsupportedError);
    });

    final bad = <String, Object?>{
      'not an object': [1, 2],
      'no countries': {'source': 'x'},
      'a country as text': doc(['France']),
      'a lowercase code': doc([country(code: 'fr')]),
      'a 3-letter code': doc([country(code: 'FRA')]),
      'no name': doc([country(name: null)]),
      'a label of 1 number': doc([
        country(label: [5]),
      ]),
      'no shapes': doc([country(polygons: [])]),
      'a ring of 3 points': doc([
        country(
          polygons: [
            [
              [0, 0, 1, 0, 0, 0],
            ],
          ],
        ),
      ]),
      'a ring with an odd length': doc([
        country(
          polygons: [
            [
              [0, 0, 1, 0, 1, 1, 0, 0, 5],
            ],
          ],
        ),
      ]),
      'a ring with text in it': doc([
        country(
          polygons: [
            [
              [0, 0, 1, 0, 1, 1, 0, '0'],
            ],
          ],
        ),
      ]),
    };
    bad.forEach((name, json) {
      test('$name: FormatException', () {
        expect(() => WorldMapData.fromJson(json), throwsFormatException);
      });
    });
  });

  group('the bundled world.json', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    late WorldMapData map;

    setUpAll(() async => map = await WorldMapData.load(rootBundle));

    test('is at most 1 MB', () {
      expect(File(WorldMapData.assetPath).lengthSync(), lessThan(1024 * 1024));
    });

    test('has about 240 countries, each code once', () {
      expect(map.countries.length, inInclusiveRange(235, 245));
      final codes = [
        for (final c in map.countries)
          if (c.code != null) c.code,
      ];
      expect(codes.toSet().length, codes.length);
      // Only the 3 places with no ISO code are left without one.
      expect(map.countries.length - codes.length, 3);
    });

    test('has the big, the small and the ones with special codes', () {
      for (final code in [
        'US', 'BR', 'AU', 'AQ', // big
        'IL', 'PS', 'FR', 'NO', 'XK', // FR, NO, XK need ISO_A2_EH
        'VA', 'MC', 'SG', 'MT', 'NR', // tiny
      ]) {
        expect(map.byCode, contains(code), reason: code);
      }
    });

    test('every country is inside the map', () {
      final edge = EqualEarth.bounds.inflate(1e-3);
      for (final c in map.countries) {
        final b = c.path.getBounds();
        expect(b.isEmpty, isFalse, reason: c.name);
        expect(edge.contains(b.topLeft), isTrue, reason: c.name);
        expect(edge.contains(b.bottomRight), isTrue, reason: c.name);
        expect(edge.contains(c.label), isTrue, reason: c.name);
      }
    });

    test('the name is written inside the country', () {
      for (final code in ['FR', 'IL', 'US', 'BR', 'AU', 'JP', 'ZA', 'IN']) {
        final c = map.byCode[code]!;
        expect(c.path.contains(c.label), isTrue, reason: code);
      }
    });

    test('Lesotho is a hole in South Africa', () {
      final lesotho = map.byCode['LS']!.label;
      expect(map.byCode['LS']!.path.contains(lesotho), isTrue);
      expect(map.byCode['ZA']!.path.contains(lesotho), isFalse);
    });

    test('the main shape of France is mainland France', () {
      final france = map.byCode['FR']!.mainBounds;
      expect(france.contains(EqualEarth.project(2.35, 48.86)), isTrue); // Paris
      // French Guiana is part of France, but not of its main shape.
      expect(france.contains(EqualEarth.project(-53, 4)), isFalse);
    });

    test('Alaska and Hawaii are part of the US', () {
      final us = map.byCode['US']!.path;
      expect(us.contains(EqualEarth.project(-150, 64)), isTrue); // Alaska
      expect(us.contains(EqualEarth.project(-155.5, 19.6)), isTrue); // Hawaii
    });
  });
}
