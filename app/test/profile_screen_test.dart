import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:tripshare/map/equal_earth.dart';
import 'package:tripshare/map/world_map_view.dart';
import 'package:tripshare/widgets/floating_nav_bar.dart';
import 'package:tripshare/widgets/stats.dart';

import 'fakes.dart';

/// Logged in from a saved token, then the Profile tab opened.
/// GET_MY_PROFILE answers [profile] (dana's plain profile if none).
Future<FakeApiClient> openProfile(WidgetTester tester, {Json? profile}) async {
  final api = await pumpApp(tester, {
    'GET_MY_PROFILE': (_) => profile ?? profileJson(),
  }, savedToken: 'saved');
  await tester.tap(find.byTooltip('Profile'));
  await tester.pumpAndSettle();
  return api;
}

/// Taps one of Map | Trips | Drafts (not the "Trips" count), scrolling
/// the page first if a long bio pushed the tab bar below the screen.
Future<void> openProfileTab(WidgetTester tester, String name) async {
  final tab = find.descendant(
    of: find.byType(TabBar),
    matching: find.text(name),
  );
  await tester.scrollUntilVisible(
    tab,
    200,
    scrollable: find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    ),
  );
  await tester.tap(tab);
  await tester.pumpAndSettle();
}

/// The number [value] above the label [label].
Finder stat(String value, String label) => find.byWidgetPredicate(
  (widget) => widget is Stat && widget.value == value && widget.label == label,
);

final bar = find.byType(FloatingNavBar);

void main() {
  group('header', () {
    testWidgets('@username, name, counts, bio and the two buttons', (
      tester,
    ) async {
      await openProfile(
        tester,
        profile: profileJson(
          displayName: 'Dana Levi',
          bio: 'Backpacking since 2019',
          trips: 3,
          followers: 12,
          following: 7,
        ),
      );

      expect(find.widgetWithText(AppBar, '@dana'), findsOneWidget);
      expect(find.text('Dana Levi'), findsOneWidget);
      expect(stat('3', 'Trips'), findsOneWidget);
      expect(stat('12', 'Followers'), findsOneWidget);
      expect(stat('7', 'Following'), findsOneWidget);
      expect(find.text('Backpacking since 2019'), findsOneWidget);
      expect(
        find.widgetWithText(OutlinedButton, 'Edit profile'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(OutlinedButton, 'Share profile'),
        findsOneWidget,
      );
    });

    testWidgets('one of each: Trip and Follower, singular', (tester) async {
      await openProfile(
        tester,
        profile: profileJson(trips: 1, followers: 1, following: 1),
      );

      expect(stat('1', 'Trip'), findsOneWidget);
      expect(stat('1', 'Follower'), findsOneWidget);
      expect(stat('1', 'Following'), findsOneWidget);
    });

    testWidgets('a lock only on a private account', (tester) async {
      await openProfile(tester);
      expect(find.byIcon(PhosphorIconsFill.lock), findsNothing);
    });

    testWidgets('private: a lock next to the username', (tester) async {
      await openProfile(tester, profile: profileJson(accountType: 'private'));
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.byIcon(PhosphorIconsFill.lock),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Share profile and Edit profile: "in development"', (
      tester,
    ) async {
      await openProfile(tester);

      await tester.tap(find.text('Share profile'));
      await tester.pumpAndSettle();
      expect(find.text('Share profile is in development'), findsOneWidget);

      await tester.tap(find.text('Edit profile'));
      await tester.pumpAndSettle();
      expect(find.text('Edit profile is in development'), findsOneWidget);
      // The new message replaced the old one.
      expect(find.text('Share profile is in development'), findsNothing);
    });
  });

  group('tabs', () {
    testWidgets('Map is open first: the card and the 2 stats', (tester) async {
      await openProfile(tester, profile: profileJson(visited: ['BB', 'CC']));

      final tabs = tester.widget<TabBar>(find.byType(TabBar));
      expect(tabs.controller!.index, 0);
      final map = tester.widget<WorldMapView>(find.byType(WorldMapView));
      expect(map.visited, {'BB', 'CC'});
      expect(map.interactive, isFalse); // a still card, no zoom
      expect(stat('2', 'Countries'), findsOneWidget);
      expect(stat('1%', 'of the world'), findsOneWidget); // 2/195 = 1.03%
    });

    testWidgets('one country: "Country", singular', (tester) async {
      await openProfile(tester, profile: profileJson(visited: ['BB']));
      expect(stat('1', 'Country'), findsOneWidget);
    });

    testWidgets('no trips yet: 0 Countries, 0% of the world', (tester) async {
      await openProfile(tester);
      expect(stat('0', 'Countries'), findsOneWidget);
      expect(stat('0%', 'of the world'), findsOneWidget);
    });

    testWidgets('the card has the map\'s own shape, inside the margins', (
      tester,
    ) async {
      await openProfile(tester);

      final map = tester.getRect(find.byType(WorldMapView));
      expect(
        map.width / map.height,
        closeTo(EqualEarth.bounds.size.aspectRatio, 0.01),
      );
      // 800 wide: 20 page margin + 12 inside the card, on each side.
      expect(map.left, 32);
      expect(map.right, 800 - 32);
    });

    testWidgets('Trips: "No trips yet", and Create a trip opens Create', (
      tester,
    ) async {
      await openProfile(tester);
      await openProfileTab(tester, 'Trips');

      expect(find.byType(WorldMapView), findsNothing);
      expect(find.text('No trips yet'), findsOneWidget);

      await tester.tap(find.text('Create a trip'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, 'Create'), findsOneWidget);
      expect(find.text('In development'), findsOneWidget);
    });

    testWidgets('Drafts: "In development"', (tester) async {
      await openProfile(tester);
      await openProfileTab(tester, 'Drafts');

      expect(find.text('In development'), findsOneWidget);
      expect(find.byIcon(PhosphorIconsRegular.hammer), findsOneWidget);
    });

    testWidgets('back to Map shows the map again', (tester) async {
      await openProfile(tester);
      await openProfileTab(tester, 'Drafts');
      await openProfileTab(tester, 'Map');

      expect(find.byType(WorldMapView), findsOneWidget);
    });

    testWidgets('the open tab stays after visiting another nav tab', (
      tester,
    ) async {
      await openProfile(tester);
      await openProfileTab(tester, 'Trips');
      await tester.tap(find.byTooltip('Home'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();

      expect(find.text('No trips yet'), findsOneWidget);
    });
  });

  group('loading (design §5.3)', () {
    testWidgets('a spinner until the profile comes; the top bar at once', (
      tester,
    ) async {
      final answer = Completer<Json>();
      var calls = 0;
      await pumpApp(tester, {
        // 1st: the saved token is checked at start; 2nd: the profile page.
        'GET_MY_PROFILE': (_) {
          calls++;
          if (calls == 1) return profileJson();
          return answer.future;
        },
      }, savedToken: 'saved');
      await tester.tap(find.byTooltip('Profile'));
      await tester.pump(); // not pumpAndSettle: a spinner never settles
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.widgetWithText(AppBar, '@dana'), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);

      answer.complete(profileJson(bio: 'Hello'));
      await tester.pumpAndSettle();
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.text('Hello'), findsOneWidget);
    });

    testWidgets('offline: a message and Retry, which loads it again', (
      tester,
    ) async {
      var calls = 0;
      await pumpApp(tester, {
        'GET_MY_PROFILE': (_) {
          calls++;
          if (calls == 2) offline(); // only the profile page's request
          return profileJson();
        },
      }, savedToken: 'saved');
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();

      expect(find.text("Couldn't load your profile"), findsOneWidget);
      expect(find.text("Can't reach the server. Try again."), findsOneWidget);
      expect(find.byType(TabBar), findsNothing);

      await tester.tap(find.widgetWithText(FilledButton, 'Retry'));
      await tester.pumpAndSettle();
      expect(calls, 3);
      expect(find.byType(TabBar), findsOneWidget);
      expect(find.text("Couldn't load your profile"), findsNothing);
    });

    testWidgets('the session ended (205): back to Welcome', (tester) async {
      var calls = 0;
      await pumpApp(tester, {
        'GET_MY_PROFILE': (_) {
          calls++;
          if (calls == 2) apiError(205, 'SESSION_EXPIRED');
          return profileJson();
        },
      }, savedToken: 'saved');
      await tester.tap(find.byTooltip('Profile'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilledButton, 'Get started'), findsOneWidget);
      expect(bar, findsNothing);
    });
  });

  group('settings', () {
    testWidgets('☰ opens Settings and activity over the whole screen', (
      tester,
    ) async {
      await openProfile(tester);
      await tester.tap(find.byTooltip('Settings and activity'));
      await tester.pumpAndSettle();

      expect(
        find.widgetWithText(AppBar, 'Settings and activity'),
        findsOneWidget,
      );
      expect(bar, findsNothing); // no nav bar on this page

      // The back arrow (the Phosphor caret) returns to the profile.
      expect(find.byIcon(PhosphorIconsRegular.caretLeft), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(AppBar, '@dana'), findsOneWidget);
      expect(bar, findsOneWidget);
    });
  });

  group('layout', () {
    testWidgets('the page ends above the nav bar, not under it', (
      tester,
    ) async {
      await openProfile(tester);

      final page = tester.getRect(find.byType(CustomScrollView));
      expect(page.bottom, lessThanOrEqualTo(tester.getRect(bar).top));
    });

    testWidgets('a narrow phone (320 wide), long texts: no overflow', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await openProfile(
        tester,
        profile: profileJson(
          displayName: 'A very long display name that goes on and on',
          accountType: 'private',
          bio: 'A long bio. ' * 25,
          trips: 1234,
          followers: 56789,
          following: 1234,
        ),
      );
      expect(tester.takeException(), isNull);

      for (final tab in ['Trips', 'Drafts']) {
        await openProfileTab(tester, tab);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
