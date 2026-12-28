import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

/// Logged in from a saved token: the app opens on the tabs.
Future<FakeApiClient> pumpLoggedIn(WidgetTester tester) => pumpApp(tester, {
  'GET_MY_PROFILE': profileOk,
  'LOGOUT': (_) => {},
}, savedToken: 'saved');

Future<void> openTab(WidgetTester tester, String name) async {
  await tester.tap(find.byTooltip(name));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('5 tabs, icons only, Home first', (tester) async {
    await pumpLoggedIn(tester);

    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.destinations.map((d) => (d as NavigationDestination).label), [
      'Home',
      'Chat',
      'Create',
      'Search',
      'Profile',
    ]);
    expect(bar.labelBehavior, NavigationDestinationLabelBehavior.alwaysHide);
    expect(bar.selectedIndex, 0);
    expect(find.widgetWithText(AppBar, 'Home'), findsOneWidget);
  });

  for (final tab in ['Home', 'Chat', 'Create', 'Search']) {
    testWidgets('$tab says "In development"', (tester) async {
      await pumpLoggedIn(tester);
      await openTab(tester, tab);

      expect(find.widgetWithText(AppBar, tab), findsOneWidget);
      expect(find.text('In development'), findsOneWidget);
    });
  }

  testWidgets('Profile shows the account name on top', (tester) async {
    await pumpLoggedIn(tester);
    await openTab(tester, 'Profile');

    expect(find.widgetWithText(AppBar, 'dana'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Log out'), findsOneWidget);
  });

  testWidgets('Log out: LOGOUT sent, back to Welcome', (tester) async {
    final api = await pumpLoggedIn(tester);
    await openTab(tester, 'Profile');
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();

    expect(api.calls.last.action, 'LOGOUT');
    expect(find.widgetWithText(FilledButton, 'Get started'), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });
}
