import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/network/api_client.dart';
import 'package:tripshare/screens/auth_form.dart';
import 'package:tripshare/validation.dart';

import 'fakes.dart';

/// Logged in, on Settings > Change password.
Future<FakeApiClient> openChangePassword(
  WidgetTester tester, {
  Handler change = _ok,
}) async {
  final api = await pumpApp(tester, {
    'GET_MY_PROFILE': profileOk,
    'CHANGE_PASSWORD': change,
  }, savedToken: 'saved');
  await tester.tap(find.byTooltip('Profile'));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Settings and activity'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Change password'));
  await tester.pumpAndSettle();
  return api;
}

Json _ok(Json _) => {};

Finder field(String label) => find.descendant(
  of: find.widgetWithText(LabeledField, label),
  matching: find.byType(TextFormField),
);

/// The message [text] under the field labeled [label].
Finder under(String label, String text) => find.descendant(
  of: find.widgetWithText(LabeledField, label),
  matching: find.text(text),
);

Future<void> fill(
  WidgetTester tester, {
  String current = 'OldPass123',
  String next = 'NewPass456',
  String? repeat,
}) async {
  await tester.enterText(field('Current password'), current);
  await tester.enterText(field('New password'), next);
  await tester.enterText(field('Repeat new password'), repeat ?? next);
}

Future<void> submit(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Change password'));
  await tester.pumpAndSettle();
}

int sent(FakeApiClient api) =>
    api.calls.where((call) => call.action == 'CHANGE_PASSWORD').length;

void main() {
  testWidgets('the page: a note and the 3 password fields', (tester) async {
    await openChangePassword(tester);

    expect(find.widgetWithText(AppBar, 'Change password'), findsOneWidget);
    expect(find.textContaining('Every other phone'), findsOneWidget);
    expect(find.byType(PasswordField), findsNWidgets(3));
  });

  testWidgets('success: both sent, "Password changed", still logged in', (
    tester,
  ) async {
    final api = await openChangePassword(tester);
    await fill(tester);
    await submit(tester);

    expect(api.calls.last.payload, {
      'old_password': 'OldPass123',
      'new_password': 'NewPass456',
    });
    expect(find.text('Password changed'), findsOneWidget);
    expect(
      find.widgetWithText(AppBar, 'Settings and activity'),
      findsOneWidget,
    );
    expect(api.sessionToken, 'saved');
  });

  testWidgets('broken rules: messages under the fields, nothing sent', (
    tester,
  ) async {
    final api = await openChangePassword(tester);
    await fill(tester, current: '', next: 'short', repeat: 'other');
    await submit(tester);

    expect(
      under('Current password', 'Enter your current password'),
      findsOneWidget,
    );
    expect(
      under('New password', '8-128 characters, with a letter and a digit'),
      findsOneWidget,
    );
    expect(
      under('Repeat new password', "The passwords don't match"),
      findsOneWidget,
    );
    expect(sent(api), 0);
  });

  testWidgets('a wrong current password (201): under that field', (
    tester,
  ) async {
    final api = await openChangePassword(
      tester,
      change: (_) => apiError(201, 'INVALID_CREDENTIALS'),
    );
    await fill(tester, current: 'WrongPass1');
    await submit(tester);

    expect(under('Current password', 'Wrong password'), findsOneWidget);
    expect(api.sessionToken, 'saved');

    // Typing again clears it.
    await tester.enterText(field('Current password'), 'OldPass123');
    await tester.pump();
    expect(find.text('Wrong password'), findsNothing);
  });

  testWidgets("the server's 106: the rule under the new password", (
    tester,
  ) async {
    await openChangePassword(
      tester,
      change: (_) => throw const ApiException(
        106,
        'VALIDATION_ERROR',
        'password: 8-128 characters, with a letter and a digit',
      ),
    );
    await fill(tester);
    await submit(tester);

    expect(under('New password', passwordRule), findsOneWidget);
  });

  testWidgets('offline: a message above the button, still on the page', (
    tester,
  ) async {
    await openChangePassword(tester, change: (_) => offline());
    await fill(tester);
    await submit(tester);

    expect(find.text("Can't reach the server. Try again."), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Change password'), findsOneWidget);
  });

  testWidgets('the session ended (205): back to Welcome', (tester) async {
    await openChangePassword(
      tester,
      change: (_) => apiError(205, 'SESSION_INVALID'),
    );
    await fill(tester);
    await submit(tester);

    expect(find.widgetWithText(FilledButton, 'Get started'), findsOneWidget);
  });
}
