import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/map/world_map_view.dart';
import 'package:tripshare/screens/map_screen.dart';
import 'package:tripshare/widgets/floating_nav_bar.dart';
import 'package:tripshare/widgets/stats.dart';

import 'fakes.dart';

/// Logged in, on My Profile, with [visited] on the map.
Future<void> openProfile(WidgetTester tester, List<String> visited) async {
  await pumpApp(tester, {
    'GET_MY_PROFILE': (_) => profileJson(visited: visited),
  }, savedToken: 'saved');
  await tester.tap(find.byTooltip('Profile'));
  await tester.pumpAndSettle();
}

Future<void> openFullMap(WidgetTester tester) async {
  await tester.tap(find.bySemanticsLabel('Open the full map'));
  await tester.pumpAndSettle();
}

Finder stat(String value, String label) => find.byWidgetPredicate(
  (widget) => widget is Stat && widget.value == value && widget.label == label,
);

void main() {
  testWidgets('tapping the card opens the full map, with no nav bar', (
    tester,
  ) async {
    await openProfile(tester, ['BB', 'CC']);
    await openFullMap(tester);

    expect(find.byType(MapScreen), findsOneWidget);
    expect(find.byType(FloatingNavBar), findsNothing);
    final map = tester.widget<WorldMapView>(find.byType(WorldMapView));
    expect(map.interactive, isTrue); // pinch and drag
    expect(map.visited, {'BB', 'CC'});
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });

  testWidgets('the sheet: N Countries and N% of the world', (tester) async {
    await openProfile(tester, ['BB', 'CC']);
    await openFullMap(tester);

    final sheet = find.descendant(
      of: find.byType(MapScreen),
      matching: find.byType(MapStats),
    );
    expect(sheet, findsOneWidget);
    expect(
      find.descendant(of: sheet, matching: stat('2', 'Countries')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: sheet, matching: stat('1%', 'of the world')),
      findsOneWidget,
    );
  });

  testWidgets('the map fills the page above the sheet', (tester) async {
    await openProfile(tester, []);
    await openFullMap(tester);

    final screen = tester.getRect(find.byType(MapScreen));
    final map = tester.getRect(find.byType(WorldMapView));
    final sheet = tester.getRect(
      find
          .ancestor(
            of: find.byType(MapStats),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    expect(map.top, screen.top);
    expect(map.width, screen.width);
    expect(map.bottom, sheet.top);
    expect(sheet.bottom, screen.bottom);
  });

  testWidgets('light status bar icons on the dark page', (tester) async {
    await openProfile(tester, []);
    await openFullMap(tester);

    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find.descendant(
        of: find.byType(MapScreen),
        matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
      ),
    );
    expect(region.value, SystemUiOverlayStyle.light);
  });

  testWidgets('back returns to the profile card and the nav bar', (
    tester,
  ) async {
    await openProfile(tester, ['BB']);
    await openFullMap(tester);
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.byType(MapScreen), findsNothing);
    expect(find.byType(FloatingNavBar), findsOneWidget);
    final card = tester.widget<WorldMapView>(find.byType(WorldMapView));
    expect(card.interactive, isFalse);
  });
}
