import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/map/equal_earth.dart';
import 'package:tripshare/map/world_map_data.dart';
import 'package:tripshare/map/world_map_painter.dart';

import 'fakes.dart';

const size = Size(400, 200);
const mapKey = Key('map');

/// The zoom of an InteractiveViewer at [zoom]x around the middle.
Matrix4 zoomAt(double zoom) => Matrix4.diagonal3Values(zoom, zoom, 1)
  ..setTranslationRaw(
    size.width / 2 * (1 - zoom),
    size.height / 2 * (1 - zoom),
    0,
  );

/// Paint keeps strokeWidth as a 32-bit float, so compare with that.
double float32(double value) => Float32List.fromList([value]).first;

/// Where (lon, lat) is drawn on the screen, with no zoom.
Offset onScreen(double lon, double lat) =>
    MatrixUtils.transformPoint(fitMatrix(size), EqualEarth.project(lon, lat));

/// For `paints..everything`: fails if anything is blurred or blue.
/// (A `paints..path(...)` step checks only the next drawPath call.)
bool nothingLit(Symbol method, List<dynamic> arguments) {
  if (method != #drawPath) return true;
  final paint = arguments[1] as Paint;
  if (paint.maskFilter != null) throw 'It drew a glow.';
  if (paint.color == MapColors.visited) throw 'It drew a country blue.';
  return true;
}

Future<RenderObject> paintMap(
  WidgetTester tester,
  WorldMapPainter painter,
) async {
  await tester.pumpWidget(
    Center(
      child: SizedBox.fromSize(
        size: size,
        child: CustomPaint(key: mapKey, painter: painter),
      ),
    ),
  );
  return tester.renderObject(find.byKey(mapKey));
}

void main() {
  group('fitMatrix: the whole map, as big as fits, centered', () {
    Rect fitted(Size s) =>
        MatrixUtils.transformRect(fitMatrix(s), EqualEarth.bounds);

    test('a card (400x200): full width, centered up and down', () {
      final r = fitted(size);
      expect(r.left, closeTo(0, 1e-9));
      expect(r.right, closeTo(400, 1e-9));
      expect(r.top, closeTo(200 - r.bottom, 1e-9));
      expect(
        r.width / r.height,
        closeTo(EqualEarth.bounds.width / EqualEarth.bounds.height, 1e-9),
      );
    });

    test('a wide box (1000x200): full height, centered left and right', () {
      final r = fitted(const Size(1000, 200));
      expect(r.top, closeTo(0, 1e-9));
      expect(r.bottom, closeTo(200, 1e-9));
      expect(r.left, closeTo(1000 - r.right, 1e-9));
    });
  });

  group('keepMapOnScreen: no empty ocean beside the map', () {
    const phone = Size(400, 800); // tall: the map is shorter than the screen

    /// Where the map is on the screen with this zoom and pan.
    Rect mapOnScreen(Matrix4 view, Size screen) => MatrixUtils.transformRect(
      view.multiplied(fitMatrix(screen)),
      EqualEarth.bounds,
    );

    Matrix4 view(double zoom, double dx, double dy) =>
        Matrix4.diagonal3Values(zoom, zoom, 1)..setTranslationRaw(dx, dy, 0);

    test('at 1x nothing to fix: the map is already centered', () {
      expect(keepMapOnScreen(Matrix4.identity(), phone), isNull);
      expect(keepMapOnScreen(Matrix4.identity(), const Size(800, 300)), isNull);
    });

    test('2x on a tall phone: still shorter than the screen, so centered', () {
      // Dragged to the top-left corner of the old box.
      final fixed = keepMapOnScreen(view(2, 0, 0), phone)!;
      final map = mapOnScreen(fixed, phone);
      expect(map.center.dy, closeTo(400, 1e-6));
      expect(fixed.getMaxScaleOnAxis(), 2); // the zoom never changes
    });

    test('6x, dragged down too far: the map\'s top edge meets the top', () {
      final fixed = keepMapOnScreen(view(6, 0, 0), phone)!;
      final map = mapOnScreen(fixed, phone);
      expect(map.top, closeTo(0, 1e-6)); // no ocean above the map
      expect(map.bottom, greaterThan(phone.height));
      expect(map.left, closeTo(0, 1e-6)); // x was already right
    });

    test('6x, dragged left too far: the right edge meets the right', () {
      final fixed = keepMapOnScreen(view(6, -100000, -2500), phone)!;
      final map = mapOnScreen(fixed, phone);
      expect(map.right, closeTo(phone.width, 1e-6));
      expect(map.top, lessThanOrEqualTo(0));
      expect(map.bottom, greaterThanOrEqualTo(phone.height));
    });

    test('inside the edges: nothing to fix', () {
      final fixed = keepMapOnScreen(view(6, 0, 0), phone)!;
      // A small move that keeps the map covering the screen.
      final moved = fixed.clone()..translateByDouble(-10 / 6, -10 / 6, 0, 1);
      expect(keepMapOnScreen(moved, phone), isNull);
    });
  });

  group('placeLabels', () {
    late MapLabelCache labels;
    setUp(() => labels = MapLabelCache());
    tearDown(() => labels.dispose());

    List<String> namesAt(WorldMapData map, double zoom) => [
      for (final label in placeLabels(
        map: map,
        labels: labels,
        size: size,
        transform: zoomAt(zoom).multiplied(fitMatrix(size)),
        zoom: zoom,
      ))
        label.country.name,
    ];

    test('no names below 2.5x', () {
      expect(namesAt(fakeWorldMap(), 1), isEmpty);
      expect(namesAt(fakeWorldMap(), 2.4), isEmpty);
    });

    test('from 2.5x: the names that fit and are on the screen', () {
      // Dotland is too small; Noland fits but is off the screen.
      expect(namesAt(fakeWorldMap(), 2.5), ['Bigland', 'Coastland']);
      expect(namesAt(fakeWorldMap(), 3), ['Bigland', 'Coastland']);
    });

    test('a name is centered on its label point', () {
      final placed = placeLabels(
        map: fakeWorldMap(),
        labels: labels,
        size: size,
        transform: zoomAt(3).multiplied(fitMatrix(size)),
        zoom: 3,
      ).first;
      final point = MatrixUtils.transformPoint(
        zoomAt(3).multiplied(fitMatrix(size)),
        EqualEarth.project(-30, 0),
      );
      expect(placed.rect.center.dx, closeTo(point.dx, 1e-9));
      expect(placed.rect.center.dy, closeTo(point.dy, 1e-9));
    });

    test('two names would overlap: only the bigger country is written', () {
      final map = WorldMapData.fromJson({
        'countries': [
          {
            'code': 'SS',
            'name': 'Small',
            'label': [-30, 0.5],
            'polygons': [
              [squareRing(-40, -10, -20, 10)],
            ],
          },
          {
            'code': 'BB',
            'name': 'Bigland',
            'label': [-30, 0],
            'polygons': [
              [squareRing(-60, -30, 0, 30)],
            ],
          },
        ],
      });
      expect(namesAt(map, 3), ['Bigland']);
    });

    test('each name is laid out once', () {
      expect(
        identical(labels.textFor('Bigland'), labels.textFor('Bigland')),
        isTrue,
      );
    });
  });

  group('WorldMapPainter', () {
    final bigland = onScreen(-30, 0);
    final coastland = onScreen(40, 0);
    final scale = fitMatrix(size).getMaxScaleOnAxis();

    testWidgets(
      'ocean, land, the glow and fill of a visited country, borders',
      (tester) async {
        final map = await paintMap(
          tester,
          WorldMapPainter(map: fakeWorldMap(), visited: {'BB'}),
        );
        expect(
          map,
          paints
            ..rect(rect: Offset.zero & size, color: MapColors.ocean)
            ..path(color: MapColors.land)
            ..path(
              hasMaskFilter: true, // the blurred glow
              color: WorldMapPainter.glowColor,
              includes: [bigland],
              excludes: [coastland],
            )
            ..path(
              hasMaskFilter: false,
              color: MapColors.visited,
              includes: [bigland],
              excludes: [coastland],
            )
            ..path(
              style: PaintingStyle.stroke,
              color: MapColors.border,
              strokeWidth: float32(0.5 / scale), // 0.5 px on the screen
            ),
        );
      },
    );

    testWidgets('the nothingLit check does catch a glow', (tester) async {
      final map = await paintMap(
        tester,
        WorldMapPainter(map: fakeWorldMap(), visited: {'BB'}),
      );
      expect(map, isNot(paints..everything(nothingLit)));
    });

    testWidgets('nothing visited: no glow and no blue', (tester) async {
      final map = await paintMap(
        tester,
        WorldMapPainter(map: fakeWorldMap(), visited: const {}),
      );
      expect(map, paints..everything(nothingLit));
    });

    testWidgets('an unknown code is ignored', (tester) async {
      final map = await paintMap(
        tester,
        WorldMapPainter(map: fakeWorldMap(), visited: {'ZZ'}),
      );
      expect(map, paints..everything(nothingLit));
    });

    testWidgets('two visited countries both glow', (tester) async {
      final map = await paintMap(
        tester,
        WorldMapPainter(map: fakeWorldMap(), visited: {'BB', 'CC'}),
      );
      expect(
        map,
        paints
          ..path(color: MapColors.land)
          ..path(hasMaskFilter: true, includes: [bigland, coastland])
          ..path(color: MapColors.visited, includes: [bigland, coastland]),
      );
    });

    testWidgets('names only when zoomed in, and it repaints on zoom', (
      tester,
    ) async {
      final zoomPan = TransformationController();
      final labels = MapLabelCache();
      addTearDown(zoomPan.dispose);
      addTearDown(labels.dispose);

      final map = await paintMap(
        tester,
        WorldMapPainter(
          map: fakeWorldMap(),
          visited: const {},
          zoomPan: zoomPan,
          labels: labels,
        ),
      );
      expect(map, isNot(paints..paragraph()));

      zoomPan.value = zoomAt(3); // what a pinch does
      await tester.pump();
      expect(
        map,
        paints
          ..paragraph()
          ..paragraph(),
      ); // Bigland, Coastland
      expect(
        map,
        isNot(
          paints
            ..paragraph()
            ..paragraph()
            ..paragraph(),
        ),
      );
    });

    testWidgets('zoomed in, the borders stay 0.5 px', (tester) async {
      final zoomPan = TransformationController(zoomAt(4));
      addTearDown(zoomPan.dispose);
      final map = await paintMap(
        tester,
        WorldMapPainter(
          map: fakeWorldMap(),
          visited: const {},
          zoomPan: zoomPan,
        ),
      );
      final zoomed = zoomAt(4).multiplied(fitMatrix(size)).getMaxScaleOnAxis();
      expect(
        map,
        paints
          ..path(color: MapColors.land)
          ..path(
            style: PaintingStyle.stroke,
            strokeWidth: float32(0.5 / zoomed),
          ),
      );
    });

    test('shouldRepaint: only when something drawn changed', () {
      final world = fakeWorldMap();
      final painter = WorldMapPainter(map: world, visited: {'BB'});
      expect(
        painter.shouldRepaint(WorldMapPainter(map: world, visited: {'BB'})),
        isFalse,
      );
      expect(
        painter.shouldRepaint(WorldMapPainter(map: world, visited: {'CC'})),
        isTrue,
      );
      expect(
        painter.shouldRepaint(
          WorldMapPainter(map: fakeWorldMap(), visited: {'BB'}),
        ),
        isTrue,
      );
    });
  });
}
