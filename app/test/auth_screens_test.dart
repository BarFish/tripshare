import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/main.dart';
import 'package:tripshare/providers.dart';

import 'fakes.dart';

/// The whole app (router + screens + controller) with a fake server.
Future<FakeApiClient> pumpApp(
  WidgetTester tester,
  Map<String, Json Function(Json)> handlers, {
  String? savedToken,
}) async {
  final api = FakeApiClient(handlers);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        tokenStoreProvider.overrideWithValue(MemoryTokenStore(savedToken)),
      ],
      child: const TripShareApp(),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

Finder field(String label) => find.widgetWithText(TextFormField, label);

Future<void> tapButton(WidgetTester tester, String label) async {
  final button = find.widgetWithText(FilledButton, label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Json registerOk(Json _) => {'user_id': userJson['user_id']};

void main() {
  group('Login', () {
    testWidgets('no saved token: the app opens on Login', (tester) async {
      await pumpApp(tester, {});
      expect(find.text('Log in to your account'), findsOneWidget);
    });

    testWidgets('empty fields: messages, nothing sent', (tester) async {
      final api = await pumpApp(tester, {});
      await tapButton(tester, 'Log in');

      expect(find.text('Enter your email'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
      expect(api.calls, isEmpty);
    });

    testWidgets('201: one general message', (tester) async {
      await pumpApp(tester, {
        'LOGIN': (_) => apiError(201, 'INVALID_CREDENTIALS'),
      });
      await tester.enterText(field('Email'), 'dana@example.com');
      await tester.enterText(field('Password'), 'wrongpass1');
      await tapButton(tester, 'Log in');

      expect(find.text('Wrong email or password'), findsOneWidget);
      expect(find.text('Log in to your account'), findsOneWidget);
    });

    testWidgets('no server: a connection message', (tester) async {
      await pumpApp(tester, {'LOGIN': (_) => offline()});
      await tester.enterText(field('Email'), 'dana@example.com');
      await tester.enterText(field('Password'), 'secret123');
      await tapButton(tester, 'Log in');

      expect(find.text("Can't reach the server. Try again."), findsOneWidget);
    });

    testWidgets('success opens home; the email is trimmed', (tester) async {
      final api = await pumpApp(tester, {'LOGIN': loginOk});
      await tester.enterText(field('Email'), ' dana@example.com ');
      await tester.enterText(field('Password'), 'secret123');
      await tapButton(tester, 'Log in');

      expect(api.calls.single.payload['email'], 'dana@example.com');
      expect(find.text('Logged in as dana'), findsOneWidget);
    });

    testWidgets('the eye button shows the password', (tester) async {
      await pumpApp(tester, {});
      EditableText password() => tester.widget<EditableText>(
        find.descendant(
          of: field('Password'),
          matching: find.byType(EditableText),
        ),
      );

      expect(password().obscureText, isTrue);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(password().obscureText, isFalse);
    });

    testWidgets('"Sign up" link opens Register', (tester) async {
      await pumpApp(tester, {});
      await tester.tap(find.text('No account? Sign up'));
      await tester.pumpAndSettle();
      expect(find.text('Create your account'), findsOneWidget);
    });
  });

  group('Register', () {
    Future<FakeApiClient> openRegister(
      WidgetTester tester,
      Map<String, Json Function(Json)> handlers,
    ) async {
      final api = await pumpApp(tester, handlers);
      await tester.tap(find.text('No account? Sign up'));
      await tester.pumpAndSettle();
      return api;
    }

    Future<void> fill(
      WidgetTester tester, {
      String username = 'dana',
      String email = 'dana@example.com',
      String password = 'secret123',
      String? confirm,
    }) async {
      await tester.enterText(field('Username'), username);
      await tester.enterText(field('Email'), email);
      await tester.enterText(field('Password'), password);
      await tester.enterText(field('Confirm password'), confirm ?? password);
    }

    testWidgets('broken rules: field messages, nothing sent', (tester) async {
      final api = await openRegister(tester, {});
      await fill(
        tester,
        username: 'ab',
        email: 'dana',
        password: 'short',
        confirm: 'other',
      );
      await tapButton(tester, 'Sign up');

      expect(
        find.text('3-30 characters: letters, digits, _ and .'),
        findsOneWidget,
      );
      expect(find.text('Enter a valid email address'), findsOneWidget);
      expect(
        find.text('8-128 characters, with a letter and a digit'),
        findsOneWidget,
      );
      expect(find.text("Passwords don't match"), findsOneWidget);
      expect(api.calls, isEmpty);
    });

    testWidgets('202: the message under the email field', (tester) async {
      await openRegister(tester, {
        'REGISTER': (_) => apiError(202, 'EMAIL_EXISTS'),
      });
      await fill(tester);
      await tapButton(tester, 'Sign up');

      expect(
        find.descendant(
          of: field('Email'),
          matching: find.text('This email is already registered'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('203: the message under the username field', (tester) async {
      await openRegister(tester, {
        'REGISTER': (_) => apiError(203, 'USERNAME_EXISTS'),
      });
      await fill(tester);
      await tapButton(tester, 'Sign up');

      expect(
        find.descendant(
          of: field('Username'),
          matching: find.text('This username is taken'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('success: registered, logged in, home', (tester) async {
      final api = await openRegister(tester, {
        'REGISTER': registerOk,
        'LOGIN': loginOk,
      });
      await fill(tester);
      await tapButton(tester, 'Sign up');

      expect(api.calls.map((c) => c.action), ['REGISTER', 'LOGIN']);
      expect(find.text('Logged in as dana'), findsOneWidget);
    });
  });

  group('Splash and logout', () {
    testWidgets('a saved valid token opens home directly', (tester) async {
      await pumpApp(tester, {'GET_MY_PROFILE': profileOk}, savedToken: 'saved');
      expect(find.text('Logged in as dana'), findsOneWidget);
    });

    testWidgets('offline at start: Retry, then home', (tester) async {
      var online = false;
      await pumpApp(tester, {
        'GET_MY_PROFILE': (p) => online ? profileOk(p) : offline(),
      }, savedToken: 'saved');
      expect(find.text("Can't reach the server"), findsOneWidget);

      online = true;
      await tapButton(tester, 'Retry');
      expect(find.text('Logged in as dana'), findsOneWidget);
    });

    testWidgets('Log out goes back to Login', (tester) async {
      await pumpApp(tester, {
        'GET_MY_PROFILE': profileOk,
        'LOGOUT': (_) => {},
      }, savedToken: 'saved');
      await tapButton(tester, 'Log out');
      expect(find.text('Log in to your account'), findsOneWidget);
    });
  });
}
