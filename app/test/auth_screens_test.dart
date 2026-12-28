import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:tripshare/screens/auth_form.dart';

import 'fakes.dart';

/// The text field under the label [label] (the label is above the field).
Finder field(String label) => find.descendant(
  of: find.widgetWithText(LabeledField, label),
  matching: find.byType(TextFormField),
);

Future<void> tapButton(WidgetTester tester, String label) async {
  final button = find.widgetWithText(FilledButton, label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

Json registerOk(Json _) => {'user_id': userJson['user_id']};

/// After login the app opens the Home tab.
final onHome = find.widgetWithText(AppBar, 'Home');

/// The page is Login / Register: its main button is there.
final onLogin = find.widgetWithText(FilledButton, 'Log in');
final onRegister = find.widgetWithText(FilledButton, 'Sign up');

/// Logged out, the app opens on Welcome.
final onWelcome = find.widgetWithText(FilledButton, 'Get started');

/// The blue link under the button.
Finder link(String action) => find.widgetWithText(TextButton, action);

/// Starts logged out and opens Login from Welcome.
Future<FakeApiClient> openLogin(
  WidgetTester tester,
  Map<String, Json Function(Json)> handlers,
) async {
  final api = await pumpApp(tester, handlers);
  await tester.tap(link('Log in'));
  await tester.pumpAndSettle();
  return api;
}

void main() {
  group('Welcome', () {
    testWidgets('no saved token: the app opens on Welcome', (tester) async {
      await pumpApp(tester, {});
      expect(onWelcome, findsOneWidget);
      expect(find.text('Share every trip\nwith your friends'), findsOneWidget);
    });

    testWidgets('"Get started" opens Register', (tester) async {
      await pumpApp(tester, {});
      await tapButton(tester, 'Get started');
      expect(onRegister, findsOneWidget);
    });

    testWidgets('"Log in" opens Login', (tester) async {
      await pumpApp(tester, {});
      await tester.tap(link('Log in'));
      await tester.pumpAndSettle();
      expect(onLogin, findsOneWidget);
    });
  });

  group('Login', () {
    testWidgets('empty fields: messages, nothing sent', (tester) async {
      final api = await openLogin(tester, {});
      await tapButton(tester, 'Log in');

      expect(find.text('Enter your email'), findsOneWidget);
      expect(find.text('Enter your password'), findsOneWidget);
      expect(api.calls, isEmpty);
    });

    testWidgets('201: one general message', (tester) async {
      await openLogin(tester, {
        'LOGIN': (_) => apiError(201, 'INVALID_CREDENTIALS'),
      });
      await tester.enterText(field('Email'), 'dana@example.com');
      await tester.enterText(field('Password'), 'wrongpass1');
      await tapButton(tester, 'Log in');

      expect(find.text('Wrong email or password'), findsOneWidget);
      expect(onLogin, findsOneWidget);
    });

    testWidgets('no server: a connection message', (tester) async {
      await openLogin(tester, {'LOGIN': (_) => offline()});
      await tester.enterText(field('Email'), 'dana@example.com');
      await tester.enterText(field('Password'), 'secret123');
      await tapButton(tester, 'Log in');

      expect(find.text("Can't reach the server. Try again."), findsOneWidget);
    });

    testWidgets('success opens home; the email is trimmed', (tester) async {
      final api = await openLogin(tester, {'LOGIN': loginOk});
      await tester.enterText(field('Email'), ' dana@example.com ');
      await tester.enterText(field('Password'), 'secret123');
      await tapButton(tester, 'Log in');

      expect(api.calls.single.payload['email'], 'dana@example.com');
      expect(onHome, findsOneWidget);
    });

    testWidgets('the eye button shows the password', (tester) async {
      await openLogin(tester, {});
      EditableText password() => tester.widget<EditableText>(
        find.descendant(
          of: field('Password'),
          matching: find.byType(EditableText),
        ),
      );

      expect(password().obscureText, isTrue);
      expect(find.byIcon(PhosphorIconsRegular.eyeSlash), findsOneWidget);
      await tester.tap(find.byTooltip('Show password'));
      await tester.pump();
      expect(password().obscureText, isFalse);
      expect(find.byIcon(PhosphorIconsRegular.eye), findsOneWidget);
    });

    testWidgets('labels above the fields, an icon inside each', (tester) async {
      await openLogin(tester, {});
      Finder iconIn(String label, IconData icon) =>
          find.descendant(of: field(label), matching: find.byIcon(icon));

      expect(iconIn('Email', PhosphorIconsRegular.envelopeSimple), findsOne);
      expect(iconIn('Password', PhosphorIconsRegular.lockSimple), findsOne);
      // The label is a Text above the field, not inside it.
      final label = tester.getRect(find.text('Email'));
      expect(
        label.bottom,
        lessThanOrEqualTo(tester.getRect(field('Email')).top),
      );
    });

    testWidgets('the back button returns to Welcome', (tester) async {
      await openLogin(tester, {});
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(onWelcome, findsOneWidget);
    });

    testWidgets("Android's back gesture also returns to Welcome", (
      tester,
    ) async {
      await openLogin(tester, {});
      // What the system back button / gesture sends to the app.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(onWelcome, findsOneWidget);
    });

    testWidgets('"Sign up" link opens Register', (tester) async {
      await openLogin(tester, {});
      await tester.tap(link('Sign up'));
      await tester.pumpAndSettle();
      expect(onRegister, findsOneWidget);
    });
  });

  group('Register', () {
    Future<FakeApiClient> openRegister(
      WidgetTester tester,
      Map<String, Json Function(Json)> handlers,
    ) async {
      final api = await pumpApp(tester, handlers);
      await tapButton(tester, 'Get started');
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

    testWidgets('the back button returns to Welcome', (tester) async {
      await openRegister(tester, {});
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(onWelcome, findsOneWidget);
    });

    testWidgets('"Log in" opens Login', (tester) async {
      await openRegister(tester, {});
      await tester.ensureVisible(link('Log in'));
      await tester.tap(link('Log in'));
      await tester.pumpAndSettle();
      expect(onLogin, findsOneWidget);
    });

    testWidgets('success: registered, logged in, home', (tester) async {
      final api = await openRegister(tester, {
        'REGISTER': registerOk,
        'LOGIN': loginOk,
      });
      await fill(tester);
      await tapButton(tester, 'Sign up');

      expect(api.calls.map((c) => c.action), ['REGISTER', 'LOGIN']);
      expect(onHome, findsOneWidget);
    });
  });

  group('Splash', () {
    testWidgets('a saved valid token opens home directly', (tester) async {
      await pumpApp(tester, {'GET_MY_PROFILE': profileOk}, savedToken: 'saved');
      expect(onHome, findsOneWidget);
    });

    testWidgets('offline at start: Retry, then home', (tester) async {
      var online = false;
      await pumpApp(tester, {
        'GET_MY_PROFILE': (p) => online ? profileOk(p) : offline(),
      }, savedToken: 'saved');
      expect(find.text("Can't reach the server"), findsOneWidget);

      online = true;
      await tapButton(tester, 'Retry');
      expect(onHome, findsOneWidget);
    });
  });
}
