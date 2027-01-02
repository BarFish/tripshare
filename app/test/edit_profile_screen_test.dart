import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/network/api_client.dart';
import 'package:tripshare/screens/auth_form.dart';
import 'package:tripshare/validation.dart';
import 'package:tripshare/widgets/floating_nav_bar.dart';

import 'fakes.dart';

/// UPDATE_PROFILE as the server answers: the new profile ("" clears bio).
Json updateOk(Json payload) => {
  'profile': {
    ...userJson,
    'display_name': payload['display_name'],
    'bio': payload['bio'] == '' ? null : payload['bio'],
    'profile_photo_id': null,
  },
};

/// Logged in as "Dana" with [bio], on the Edit Profile page.
Future<FakeApiClient> openEditProfile(
  WidgetTester tester, {
  String? bio = 'Hi there',
  Handler update = updateOk,
}) async {
  final api = await pumpApp(tester, {
    'GET_MY_PROFILE': (_) => profileJson(displayName: 'Dana', bio: bio),
    'UPDATE_PROFILE': update,
  }, savedToken: 'saved');
  await tester.tap(find.byTooltip('Profile'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Edit profile'));
  await tester.pumpAndSettle();
  return api;
}

/// The text box under the label [label].
Finder field(String label) => find.descendant(
  of: find.widgetWithText(LabeledField, label),
  matching: find.byType(TextFormField),
);

String textOf(WidgetTester tester, String label) =>
    tester.widget<TextFormField>(field(label)).controller!.text;

Future<void> save(WidgetTester tester) async {
  await tester.tap(find.widgetWithText(FilledButton, 'Save'));
  await tester.pumpAndSettle();
}

int updates(FakeApiClient api) =>
    api.calls.where((call) => call.action == 'UPDATE_PROFILE').length;

final bar = find.byType(FloatingNavBar);

void main() {
  testWidgets('opens over the whole screen with the current name and bio', (
    tester,
  ) async {
    await openEditProfile(tester);

    expect(find.widgetWithText(AppBar, 'Edit profile'), findsOneWidget);
    expect(bar, findsNothing);
    expect(textOf(tester, 'Name'), 'Dana');
    expect(textOf(tester, 'Bio'), 'Hi there');
    expect(find.text('8 / 300'), findsOneWidget);
  });

  testWidgets('Save: the trimmed values are sent, the profile shows them', (
    tester,
  ) async {
    final api = await openEditProfile(tester);
    await tester.enterText(field('Name'), '  Maya Cohen  ');
    await tester.enterText(field('Bio'), 'Line one\nLine two ');
    await save(tester);

    expect(api.calls.last.action, 'UPDATE_PROFILE');
    expect(api.calls.last.payload, {
      'display_name': 'Maya Cohen',
      'bio': 'Line one\nLine two',
    });
    // Back on My Profile, with the new values and a short message.
    expect(find.text('Profile saved'), findsOneWidget);
    expect(find.text('Maya Cohen'), findsOneWidget);
    expect(find.text('Line one\nLine two'), findsOneWidget);
    // The nav bar avatar got the new first letter (AuthController).
    expect(find.descendant(of: bar, matching: find.text('M')), findsOneWidget);
  });

  testWidgets('an empty bio clears it', (tester) async {
    final api = await openEditProfile(tester);
    await tester.enterText(field('Bio'), '   ');
    await save(tester);

    expect(api.calls.last.payload['bio'], '');
    expect(find.text('Hi there'), findsNothing);
    expect(find.text('Profile saved'), findsOneWidget);
  });

  testWidgets('nothing changed: nothing sent, back to the profile', (
    tester,
  ) async {
    final api = await openEditProfile(tester);
    await tester.enterText(field('Name'), 'Dana '); // the same once trimmed
    await save(tester);

    expect(updates(api), 0);
    expect(find.widgetWithText(AppBar, '@dana'), findsOneWidget);
  });

  testWidgets('broken rules: messages under the fields, nothing sent', (
    tester,
  ) async {
    final api = await openEditProfile(tester);
    await tester.enterText(field('Name'), '   ');
    await tester.enterText(field('Bio'), 'a' * 301);
    await tester.pump();
    expect(find.text('301 / 300'), findsOneWidget);

    await save(tester);
    expect(find.text(displayNameRule), findsOneWidget);
    expect(find.text(bioRule), findsOneWidget);
    expect(updates(api), 0);
  });

  testWidgets("the server's 106 for the name: under the name field", (
    tester,
  ) async {
    await openEditProfile(
      tester,
      update: (_) => throw const ApiException(
        106,
        'VALIDATION_ERROR',
        'display_name: 1-50 characters, on one line',
      ),
    );
    await tester.enterText(field('Name'), 'Maya');
    await save(tester);

    expect(
      find.descendant(
        of: find.widgetWithText(LabeledField, 'Name'),
        matching: find.text(displayNameRule),
      ),
      findsOneWidget,
    );
    // Typing again clears the message.
    await tester.enterText(field('Name'), 'Maya L');
    await tester.pump();
    expect(find.text(displayNameRule), findsNothing);
  });

  testWidgets('offline: a message above Save, the page and fields stay', (
    tester,
  ) async {
    await openEditProfile(tester, update: (_) => offline());
    await tester.enterText(field('Name'), 'Maya');
    await save(tester);

    expect(find.text("Can't reach the server. Try again."), findsOneWidget);
    expect(find.widgetWithText(AppBar, 'Edit profile'), findsOneWidget);
    expect(textOf(tester, 'Name'), 'Maya');
  });

  testWidgets('while saving: a spinner, and Save can\'t be pressed again', (
    tester,
  ) async {
    final answer = Completer<Json>();
    final api = await openEditProfile(tester, update: (_) => answer.future);
    await tester.enterText(field('Name'), 'Maya');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pump();

    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
    expect(
      find.descendant(
        of: find.byType(FilledButton),
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(updates(api), 1);

    answer.complete(updateOk({'display_name': 'Maya', 'bio': 'Hi there'}));
    await tester.pumpAndSettle();
    expect(find.text('Profile saved'), findsOneWidget);
  });

  testWidgets('the avatar letter follows the name as it is typed', (
    tester,
  ) async {
    await openEditProfile(tester);
    final page = find.byType(ListView);
    expect(find.descendant(of: page, matching: find.text('D')), findsOneWidget);

    await tester.enterText(field('Name'), 'Maya');
    await tester.pump();
    expect(find.descendant(of: page, matching: find.text('M')), findsOneWidget);
  });

  testWidgets('back without saving: nothing sent', (tester) async {
    final api = await openEditProfile(tester);
    await tester.enterText(field('Name'), 'Maya');
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(updates(api), 0);
    expect(find.text('Dana'), findsOneWidget); // the profile, unchanged
  });
}
