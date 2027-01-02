import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/widgets/floating_nav_bar.dart';

import 'fakes.dart';

/// Logged in, with Settings and activity opened from the profile's ☰.
Future<FakeApiClient> openSettings(
  WidgetTester tester, {
  Handler? logout,
}) async {
  final api = await pumpApp(tester, {
    'GET_MY_PROFILE': profileOk,
    'LOGOUT': logout ?? (_) => {},
  }, savedToken: 'saved');
  await tester.tap(find.byTooltip('Profile'));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Settings and activity'));
  await tester.pumpAndSettle();
  return api;
}

final logOut = find.widgetWithText(ListTile, 'Log out');

void main() {
  testWidgets('Log out: LOGOUT sent, the token forgotten, back to Welcome', (
    tester,
  ) async {
    final api = await openSettings(tester);
    await tester.tap(logOut);
    await tester.pumpAndSettle();

    expect(api.calls.last.action, 'LOGOUT');
    expect(api.calls.last.token, 'saved');
    expect(api.sessionToken, isNull);
    expect(find.widgetWithText(FilledButton, 'Get started'), findsOneWidget);
    expect(find.byType(FloatingNavBar), findsNothing);
  });

  testWidgets('while logging out: a spinner, and a 2nd tap does nothing', (
    tester,
  ) async {
    final answer = Completer<Json>();
    final api = await openSettings(tester, logout: (_) => answer.future);
    await tester.tap(logOut);
    await tester.pump();

    expect(
      find.descendant(
        of: logOut,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(tester.widget<ListTile>(logOut).enabled, isFalse);
    await tester.tap(logOut, warnIfMissed: false); // disabled: not sent
    await tester.pump();
    expect(api.calls.where((call) => call.action == 'LOGOUT').length, 1);

    answer.complete({});
    await tester.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Get started'), findsOneWidget);
  });

  testWidgets('offline: logged out on the phone anyway', (tester) async {
    await openSettings(tester, logout: (_) => offline());
    await tester.tap(logOut);
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Get started'), findsOneWidget);
  });
}
