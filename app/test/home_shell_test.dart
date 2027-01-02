import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:tripshare/theme.dart';
import 'package:tripshare/widgets/avatar.dart';
import 'package:tripshare/widgets/floating_nav_bar.dart';

import 'fakes.dart';

/// Logged in from a saved token: the app opens on the tabs.
Future<FakeApiClient> pumpLoggedIn(WidgetTester tester) =>
    pumpApp(tester, {'GET_MY_PROFILE': profileOk}, savedToken: 'saved');

Future<void> openTab(WidgetTester tester, String name) async {
  await tester.tap(find.byTooltip(name));
  await tester.pumpAndSettle();
}

final bar = find.byType(FloatingNavBar);

/// Text shown inside the bar (only the open tab shows its name).
Finder inBar(String text) =>
    find.descendant(of: bar, matching: find.text(text));

void main() {
  testWidgets('the bar: 4 tabs in the pill + Create, Home open first', (
    tester,
  ) async {
    await pumpLoggedIn(tester);

    final items = tester.widget<FloatingNavBar>(bar).items;
    expect(items.map((item) => item.label), [
      'Home',
      'Chat',
      'Search',
      'Profile',
    ]);
    expect(find.byTooltip('Create'), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Home'), findsOneWidget);
    // Only the open tab shows its name, with a filled icon.
    expect(inBar('Home'), findsOneWidget);
    expect(inBar('Chat'), findsNothing);
    expect(find.byIcon(PhosphorIconsFill.house), findsOneWidget);
  });

  testWidgets('the bar floats: space on both sides and below', (tester) async {
    await pumpLoggedIn(tester);

    final screen = tester.getRect(find.byType(Scaffold).first);
    final pill = tester.getRect(
      find.descendant(of: bar, matching: find.byType(Row)).first,
    );
    expect(pill.left, greaterThan(screen.left));
    expect(pill.right, lessThan(screen.right));
    expect(pill.bottom, lessThan(screen.bottom));
  });

  testWidgets('a narrow phone (320 wide): no overflow', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpLoggedIn(tester);
    await openTab(tester, 'Profile');

    expect(tester.takeException(), isNull);
    // No room for the name: the open tab shows only the avatar.
    expect(inBar('Profile'), findsNothing);
  });

  for (final tab in ['Home', 'Chat', 'Create', 'Search']) {
    testWidgets('$tab says "In development"', (tester) async {
      await pumpLoggedIn(tester);
      await openTab(tester, tab);

      expect(find.widgetWithText(AppBar, tab), findsOneWidget);
      expect(find.text('In development'), findsOneWidget);
    });
  }

  testWidgets('a tab shows its name in the bar when opened', (tester) async {
    await pumpLoggedIn(tester);
    await openTab(tester, 'Chat');

    expect(inBar('Chat'), findsOneWidget);
    expect(inBar('Home'), findsNothing);
  });

  testWidgets('Create (+): no tab in the pill is open', (tester) async {
    await pumpLoggedIn(tester);
    await openTab(tester, 'Create');

    expect(tester.widget<FloatingNavBar>(bar).selected, isNull);
    for (final name in ['Home', 'Chat', 'Search', 'Profile']) {
      expect(inBar(name), findsNothing);
    }
  });

  testWidgets('the Profile tab is the avatar: the first letter', (
    tester,
  ) async {
    await pumpLoggedIn(tester);

    final avatar = find.descendant(of: bar, matching: find.byType(Avatar));
    expect(avatar, findsOneWidget);
    expect(
      find.descendant(of: avatar, matching: find.text('D')), // "dana"
      findsOneWidget,
    );
  });

  group('Avatar', () {
    test('the first letter, as a capital', () {
      expect(Avatar.initialOf('dana'), 'D');
      expect(Avatar.initialOf('  maya '), 'M');
      expect(Avatar.initialOf('élise'), 'É');
      expect(Avatar.initialOf(''), '?');
    });

    testWidgets('a blue circle of the given size', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Center(child: Avatar(name: 'dana', size: 30)),
        ),
      );
      expect(tester.getSize(find.byType(Avatar)), const Size(30, 30));
      final box = tester.widget<Container>(find.byType(Container));
      final decoration = box.decoration! as BoxDecoration;
      expect(decoration.color, AppColors.blue);
      expect(decoration.shape, BoxShape.circle);
    });
  });
}
