import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/map/equal_earth.dart';
import 'package:tripshare/map/world_map_data.dart';
import 'package:tripshare/map/world_map_painter.dart';
import 'package:tripshare/map/world_map_view.dart';

import 'fakes.dart';

/// A WorldMapView of 400x200, with [load] instead of the real file.
Future<void> pumpMap(
  WidgetTester tester, {
  bool interactive = false,
  Set<String> visited = const {'BB'},
  FutureOr<WorldMapData> Function(Ref ref)? load,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        worldMapProvider.overrideWith(load ?? (ref) => fakeWorldMap()),
      ],
      child: MaterialApp(
        home: Center(
          child: SizedBox(
            width: 400,
            height: 200,
            child: WorldMapView(visited: visited, interactive: interactive),
          ),
        ),
      ),
    ),
  );
  await tester.pump(); // the map "loads"
}

WorldMapPainter painter(WidgetTester tester) => tester
    .widgetList<CustomPaint>(find.byType(CustomPaint))
    .map((paint) => paint.painter)
    .whereType<WorldMapPainter>()
    .single;

RenderObject mapRender(WidgetTester tester) => tester.renderObject(
  find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter is WorldMapPainter,
  ),
);

/// Two fingers on the map, moved apart from [from] to [to] px.
Future<void> pinch(WidgetTester tester, double from, double to) async {
  final center = tester.getCenter(find.byType(InteractiveViewer));
  final a = await tester.startGesture(center - Offset(from / 2, 0));
  // Each finger gets the next free pointer number.
  final b = await tester.startGesture(center + Offset(from / 2, 0));
  for (var step = 1; step <= 10; step++) {
    final half = (from + (to - from) * step / 10) / 2;
    await a.moveTo(center - Offset(half, 0));
    await b.moveTo(center + Offset(half, 0));
    await tester.pump();
  }
  await a.up();
  await b.up();
  await tester.pumpAndSettle();
}

double zoomOf(WidgetTester tester) =>
    painter(tester).zoomPan!.value.getMaxScaleOnAxis();

void main() {
  group('the profile card (not interactive)', () {
    testWidgets('the whole map: no gestures, no names', (tester) async {
      await pumpMap(tester);
      expect(find.byType(InteractiveViewer), findsNothing);
      expect(painter(tester).zoomPan, isNull);
      expect(painter(tester).labels, isNull);
      expect(painter(tester).visited, {'BB'});
    });

    testWidgets('a screen reader hears what it shows', (tester) async {
      await pumpMap(tester, visited: {'BB'});
      expect(find.bySemanticsLabel('World map, 1 country visited'), findsOne);

      await pumpMap(tester, visited: {'BB', 'CC'});
      expect(find.bySemanticsLabel('World map, 2 countries visited'), findsOne);
    });
  });

  group('the full-page map (interactive)', () {
    testWidgets('dragged far past each edge: the map still covers the box', (
      tester,
    ) async {
      await pumpMap(tester, interactive: true);
      await pinch(tester, 40, 160); // about 4x

      for (final drag in const [
        Offset(0, 3000), // down: the map's top edge would leave the top
        Offset(0, -3000),
        Offset(3000, 0),
        Offset(-3000, 0),
      ]) {
        await tester.drag(find.byType(InteractiveViewer), drag);
        await tester.pumpAndSettle();

        // Where the map is, inside the 400x200 box.
        final map = MatrixUtils.transformRect(
          painter(
            tester,
          ).zoomPan!.value.multiplied(fitMatrix(const Size(400, 200))),
          EqualEarth.bounds,
        );
        expect(map.top, lessThanOrEqualTo(1e-6), reason: '$drag');
        expect(map.bottom, greaterThanOrEqualTo(200 - 1e-6), reason: '$drag');
        expect(map.left, lessThanOrEqualTo(1e-6), reason: '$drag');
        expect(map.right, greaterThanOrEqualTo(400 - 1e-6), reason: '$drag');
      }
    });

    testWidgets('zooms from 1x to 8x', (tester) async {
      await pumpMap(tester, interactive: true);
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      expect(viewer.minScale, 1);
      expect(viewer.maxScale, 8);
      expect(painter(tester).labels, isNotNull);
    });

    testWidgets('pinch to zoom in: the names appear', (tester) async {
      await pumpMap(tester, interactive: true);
      expect(mapRender(tester), isNot(paints..paragraph()));

      await pinch(tester, 40, 160); // fingers 4x further apart

      expect(zoomOf(tester), greaterThan(labelZoom));
      expect(mapRender(tester), paints..paragraph());
    });

    testWidgets('stops at 8x', (tester) async {
      await pumpMap(tester, interactive: true);
      await pinch(tester, 20, 380);
      await pinch(tester, 20, 380);
      // Two huge pinches would be about 360x: it stops at exactly 8x.
      expect(zoomOf(tester), closeTo(8, 1e-6));
    });
  });

  group('loading the map', () {
    testWidgets('while loading: only the dark ocean', (tester) async {
      final never = Completer<WorldMapData>();
      await pumpMap(tester, load: (ref) => never.future);
      expect(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is WorldMapPainter,
        ),
        findsNothing,
      );
      expect(
        find.byWidgetPredicate(
          (w) => w is ColoredBox && w.color == MapColors.ocean,
        ),
        findsOne,
      );
    });

    testWidgets('a broken file: a short message', (tester) async {
      await pumpMap(
        tester,
        load: (ref) => throw const FormatException('World map: bad'),
      );
      expect(find.text('Map not available'), findsOne);
    });

    testWidgets('the real world.json draws with France lit', (tester) async {
      final world = await tester.runAsync(() => WorldMapData.load(rootBundle));
      await pumpMap(tester, visited: {'FR'}, load: (ref) => world!);
      expect(
        mapRender(tester),
        paints
          ..path(color: MapColors.land)
          ..path(hasMaskFilter: true)
          ..path(color: MapColors.visited),
      );
      expect(tester.takeException(), isNull);
    });
  });
}
