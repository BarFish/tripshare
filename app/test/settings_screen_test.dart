import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:tripshare/config.dart';
import 'package:tripshare/main.dart';
import 'package:tripshare/screens/auth_form.dart';
import 'package:tripshare/widgets/floating_nav_bar.dart';

import 'fakes.dart';

/// UPDATE_PROFILE as the server answers a new account type.
Json accountTypeOk(Json payload) => {
  'profile': {
    ...userJson,
    'account_type': payload['account_type'],
    'bio': null,
    'profile_photo_id': null,
  },
};

/// Logged in, with Settings and activity opened from the profile's ☰.
Future<FakeApiClient> openSettings(
  WidgetTester tester, {
  String accountType = 'public',
  Map<String, Handler> handlers = const {},
}) async {
  final api = await pumpApp(tester, {
    'GET_MY_PROFILE': (_) => profileJson(accountType: accountType),
    'LOGOUT': (_) => {},
    'UPDATE_PROFILE': accountTypeOk,
    ...handlers,
  }, savedToken: 'saved');
  await tester.tap(find.byTooltip('Profile'));
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Settings and activity'));
  await tester.pumpAndSettle();
  return api;
}

final logOut = find.widgetWithText(ListTile, 'Log out');
final private = find.byType(SwitchListTile);
final welcome = find.widgetWithText(FilledButton, 'Get started');

bool switchOn(WidgetTester tester) =>
    tester.widget<SwitchListTile>(private).value;

int sent(FakeApiClient api, String action) =>
    api.calls.where((call) => call.action == action).length;

void main() {
  testWidgets('the rows, in their groups', (tester) async {
    await openSettings(tester);

    for (final text in [
      'Your activity',
      'Saved',
      'Account',
      'Private account',
      'Change password',
      'About',
      'About TripShare',
      'Version ${AppConfig.version}',
      'Log out',
      'Delete account',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('Saved: "In development", back to Settings', (tester) async {
    await openSettings(tester);
    await tester.tap(find.text('Saved'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, 'Saved'), findsOneWidget);
    expect(find.text('In development'), findsOneWidget);
    expect(find.byType(FloatingNavBar), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(
      find.widgetWithText(AppBar, 'Settings and activity'),
      findsOneWidget,
    );
  });

  group('Private account', () {
    testWidgets('on: account_type sent, and a lock on the profile', (
      tester,
    ) async {
      final api = await openSettings(tester);
      expect(switchOn(tester), isFalse);

      await tester.tap(private);
      await tester.pumpAndSettle();
      expect(api.calls.last.action, 'UPDATE_PROFILE');
      expect(api.calls.last.payload, {'account_type': 'private'});
      expect(switchOn(tester), isTrue);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byIcon(PhosphorIconsFill.lock),
        ),
        findsOneWidget,
      );
    });

    testWidgets('off again: "public" sent', (tester) async {
      final api = await openSettings(tester, accountType: 'private');
      expect(switchOn(tester), isTrue);

      await tester.tap(private);
      await tester.pumpAndSettle();
      expect(api.calls.last.payload, {'account_type': 'public'});
      expect(switchOn(tester), isFalse);
    });

    testWidgets('while sending: moved already, and it can\'t be moved', (
      tester,
    ) async {
      final answer = Completer<Json>();
      final api = await openSettings(
        tester,
        handlers: {'UPDATE_PROFILE': (_) => answer.future},
      );
      await tester.tap(private);
      await tester.pump();

      expect(switchOn(tester), isTrue);
      expect(tester.widget<SwitchListTile>(private).onChanged, isNull);
      await tester.tap(private, warnIfMissed: false);
      await tester.pump();
      expect(sent(api, 'UPDATE_PROFILE'), 1);

      answer.complete(accountTypeOk({'account_type': 'private'}));
      await tester.pumpAndSettle();
      expect(switchOn(tester), isTrue);
      expect(tester.widget<SwitchListTile>(private).onChanged, isNotNull);
    });

    testWidgets('an error: it goes back, and says why', (tester) async {
      await openSettings(
        tester,
        handlers: {'UPDATE_PROFILE': (_) => offline()},
      );
      await tester.tap(private);
      await tester.pumpAndSettle();

      expect(switchOn(tester), isFalse);
      expect(find.text("Can't reach the server. Try again."), findsOneWidget);
    });
  });

  group('About', () {
    testWidgets('the name, the version and the credits', (tester) async {
      await openSettings(tester);
      await tester.tap(find.text('About TripShare'));
      await tester.pumpAndSettle();

      final dialog = find.byType(AboutDialog);
      expect(dialog, findsOneWidget);
      expect(
        find.descendant(of: dialog, matching: find.text('TripShare')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialog, matching: find.text(AppConfig.version)),
        findsOneWidget,
      );
      expect(find.textContaining('Natural Earth'), findsOneWidget);
      expect(find.textContaining('SIL Open Font License'), findsOneWidget);
    });

    test('the version is the one in pubspec.yaml', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final version = RegExp(
        r'^version: (\S+)\+',
        multiLine: true,
      ).firstMatch(pubspec)!.group(1);
      expect(AppConfig.version, version);
    });

    testWidgets('the Outfit license is on the licenses page', (tester) async {
      registerLicenses();
      final entries = await tester.runAsync(
        () => LicenseRegistry.licenses
            .where((entry) => entry.packages.contains('Outfit font'))
            .toList(),
      );
      expect(entries, hasLength(1));
      final text = entries!.single.paragraphs.map((p) => p.text).join('\n');
      expect(text, contains('SIL OPEN FONT LICENSE'));
    });
  });

  group('Log out', () {
    testWidgets('LOGOUT sent, the token forgotten, back to Welcome', (
      tester,
    ) async {
      final api = await openSettings(tester);
      await tester.tap(logOut);
      await tester.pumpAndSettle();

      expect(api.calls.last.action, 'LOGOUT');
      expect(api.calls.last.token, 'saved');
      expect(api.sessionToken, isNull);
      expect(welcome, findsOneWidget);
      expect(find.byType(FloatingNavBar), findsNothing);
    });

    testWidgets('while logging out: a spinner, and a 2nd tap does nothing', (
      tester,
    ) async {
      final answer = Completer<Json>();
      final api = await openSettings(
        tester,
        handlers: {'LOGOUT': (_) => answer.future},
      );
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
      expect(sent(api, 'LOGOUT'), 1);

      answer.complete({});
      await tester.pumpAndSettle();
      expect(welcome, findsOneWidget);
    });

    testWidgets('offline: logged out on the phone anyway', (tester) async {
      await openSettings(tester, handlers: {'LOGOUT': (_) => offline()});
      await tester.tap(logOut);
      await tester.pumpAndSettle();

      expect(welcome, findsOneWidget);
    });
  });

  group('Delete account', () {
    final passwordField = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextFormField),
    );

    Future<void> openDialog(WidgetTester tester) async {
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
    }

    Future<void> tapDelete(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
    }

    testWidgets('Cancel: nothing sent, still on Settings', (tester) async {
      final api = await openSettings(tester);
      await openDialog(tester);
      expect(find.text('Delete account?'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(sent(api, 'DELETE_ACCOUNT'), 0);
    });

    testWidgets('no password: a message, nothing sent', (tester) async {
      final api = await openSettings(tester);
      await openDialog(tester);
      await tapDelete(tester);

      expect(find.text('Enter your password'), findsOneWidget);
      expect(sent(api, 'DELETE_ACCOUNT'), 0);
    });

    testWidgets('a wrong password (201): under the field, not deleted', (
      tester,
    ) async {
      final api = await openSettings(
        tester,
        handlers: {
          'DELETE_ACCOUNT': (_) => apiError(201, 'INVALID_CREDENTIALS'),
        },
      );
      await openDialog(tester);
      await tester.enterText(passwordField, 'wrong');
      await tapDelete(tester);

      expect(
        find.descendant(
          of: find.byType(PasswordField),
          matching: find.text('Wrong password'),
        ),
        findsOneWidget,
      );
      expect(api.sessionToken, 'saved'); // still logged in
      expect(welcome, findsNothing);
    });

    testWidgets('the right password: deleted, logged out, Welcome', (
      tester,
    ) async {
      final api = await openSettings(
        tester,
        handlers: {'DELETE_ACCOUNT': (_) => {}},
      );
      await openDialog(tester);
      await tester.enterText(passwordField, 'MyPass123');
      await tapDelete(tester);

      expect(api.calls.last.action, 'DELETE_ACCOUNT');
      expect(api.calls.last.payload, {'password': 'MyPass123'});
      expect(api.sessionToken, isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(welcome, findsOneWidget);
    });
  });
}
