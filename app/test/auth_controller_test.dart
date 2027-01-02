import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/controllers/auth_controller.dart';
import 'package:tripshare/models/user.dart';
import 'package:tripshare/network/api_client.dart';
import 'package:tripshare/providers.dart';
import 'package:tripshare/storage/secure_token_store.dart';

import 'fakes.dart';

void main() {
  late FakeApiClient api;
  late MemoryTokenStore tokens;
  late ProviderContainer container;

  /// Creates the controller (which runs restore) and waits for its state.
  Future<AsyncValue<User?>> start(
    Map<String, Json Function(Json)> handlers, {
    String? savedToken,
  }) async {
    api = FakeApiClient(handlers);
    tokens = MemoryTokenStore(savedToken);
    container = ProviderContainer(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        tokenStoreProvider.overrideWithValue(tokens),
      ],
    );
    addTearDown(container.dispose);
    await container.read(authControllerProvider.future).catchError((_) => null);
    return container.read(authControllerProvider);
  }

  AuthController controller() =>
      container.read(authControllerProvider.notifier);

  group('restore at start', () {
    test('no saved token: logged out, nothing sent', () async {
      final state = await start({});
      expect(state, const AsyncData<User?>(null));
      expect(api.calls, isEmpty);
    });

    test('a valid saved token: logged in with its profile', () async {
      final state = await start({
        'GET_MY_PROFILE': profileOk,
      }, savedToken: 'saved');
      expect(state.value!.displayName, 'dana');
      expect(api.calls.single.token, 'saved');
    });

    for (final (code, name) in [
      (204, 'SESSION_REQUIRED'),
      (205, 'SESSION_INVALID'),
      (206, 'SESSION_EXPIRED'),
    ]) {
      test('$code $name: token deleted, logged out', () async {
        final state = await start({
          'GET_MY_PROFILE': (_) => apiError(code, name),
        }, savedToken: 'old');
        expect(state, const AsyncData<User?>(null));
        expect(tokens.token, isNull);
        expect(api.sessionToken, isNull);
      });
    }

    test('no connection: error state, token kept; Retry logs in', () async {
      var online = false;
      final state = await start({
        'GET_MY_PROFILE': (p) => online ? profileOk(p) : offline(),
      }, savedToken: 'saved');

      expect(state.error, isA<ApiConnectionException>());
      expect(tokens.token, 'saved'); // not deleted: maybe only offline

      online = true;
      await controller().restoreSession();
      expect(container.read(authControllerProvider).value!.username, 'dana');
    });
  });

  group('login', () {
    test('success: token saved and used, logged in', () async {
      await start({'LOGIN': loginOk});
      await controller().login('dana@example.com', 'secret123');

      expect(api.calls.single.payload, {
        'email': 'dana@example.com',
        'password': 'secret123',
      });
      expect(tokens.token, 'new-token');
      expect(api.sessionToken, 'new-token');
      expect(container.read(authControllerProvider).value!.username, 'dana');
    });

    test('201: the error reaches the screen, still logged out', () async {
      await start({'LOGIN': (_) => apiError(201, 'INVALID_CREDENTIALS')});

      await expectLater(
        controller().login('dana@example.com', 'wrong1234'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 201)),
      );
      expect(tokens.token, isNull);
      expect(
        container.read(authControllerProvider),
        const AsyncData<User?>(null),
      );
    });
  });

  group('register', () {
    test('REGISTER then LOGIN with the same details', () async {
      await start({
        'REGISTER': (_) => {'user_id': userJson['user_id']},
        'LOGIN': loginOk,
      });
      await controller().register('dana', 'dana@example.com', 'secret123');

      expect(api.calls.map((c) => c.action), ['REGISTER', 'LOGIN']);
      expect(api.calls.first.payload, {
        'username': 'dana',
        'email': 'dana@example.com',
        'password': 'secret123',
      });
      expect(api.calls.last.payload, {
        'email': 'dana@example.com',
        'password': 'secret123',
      });
      expect(container.read(authControllerProvider).value!.username, 'dana');
    });

    test('202: the error reaches the screen, no LOGIN sent', () async {
      await start({'REGISTER': (_) => apiError(202, 'EMAIL_EXISTS')});

      await expectLater(
        controller().register('dana', 'dana@example.com', 'secret123'),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 202)),
      );
      expect(api.calls.map((c) => c.action), ['REGISTER']);
    });
  });

  group('logout', () {
    test('sends LOGOUT with the token, then forgets it', () async {
      await start({
        'GET_MY_PROFILE': profileOk,
        'LOGOUT': (_) => {},
      }, savedToken: 'saved');
      await controller().logout();

      expect(api.calls.last.action, 'LOGOUT');
      expect(api.calls.last.token, 'saved');
      expect(tokens.token, isNull);
      expect(api.sessionToken, isNull);
      expect(
        container.read(authControllerProvider),
        const AsyncData<User?>(null),
      );
    });

    test('offline: logged out on the phone anyway', () async {
      await start({
        'GET_MY_PROFILE': profileOk,
        'LOGOUT': (_) => offline(),
      }, savedToken: 'saved');
      await controller().logout();

      expect(tokens.token, isNull);
      expect(
        container.read(authControllerProvider),
        const AsyncData<User?>(null),
      );
    });
  });

  group('User.fromJson', () {
    test('reads the fields', () {
      final user = User.fromJson(userJson);
      expect(user.userId, userJson['user_id']);
      expect(user.accountType, 'public');
    });

    test('a missing or wrong field is a FormatException', () {
      expect(
        () => User.fromJson({...userJson}..remove('username')),
        throwsFormatException,
      );
      expect(
        () => User.fromJson({...userJson, 'display_name': 5}),
        throwsFormatException,
      );
      expect(() => User.fromJson(null), throwsFormatException);
    });
  });

  group('profile changes', () {
    test('userChanged: the same user gets the new name', () async {
      await start({'GET_MY_PROFILE': profileOk}, savedToken: 'saved');
      controller().userChanged(
        User.fromJson({...userJson, 'display_name': 'Dana Levi'}),
      );
      expect(
        container.read(authControllerProvider).value!.displayName,
        'Dana Levi',
      );
    });

    test('userChanged: another user is ignored', () async {
      await start({'GET_MY_PROFILE': profileOk}, savedToken: 'saved');
      controller().userChanged(
        User.fromJson({...userJson, 'user_id': 'other', 'username': 'noa'}),
      );
      expect(container.read(authControllerProvider).value!.username, 'dana');
    });

    test('sessionEnded: token deleted, logged out, nothing sent', () async {
      await start({'GET_MY_PROFILE': profileOk}, savedToken: 'saved');
      final sent = api.calls.length;

      await controller().sessionEnded();

      expect(container.read(authControllerProvider).value, isNull);
      expect(tokens.token, isNull);
      expect(api.sessionToken, isNull);
      expect(api.calls.length, sent); // no LOGOUT: the session is gone
    });
  });

  group('account', () {
    Future<void> loggedIn(Map<String, Json Function(Json)> more) =>
        start({'GET_MY_PROFILE': profileOk, ...more}, savedToken: 'saved');

    test('changePassword: sends both passwords, stays logged in', () async {
      await loggedIn({'CHANGE_PASSWORD': (_) => {}});
      await controller().changePassword('OldPass123', 'NewPass456');

      expect(api.calls.last.action, 'CHANGE_PASSWORD');
      expect(api.calls.last.payload, {
        'old_password': 'OldPass123',
        'new_password': 'NewPass456',
      });
      expect(tokens.token, 'saved');
      expect(container.read(authControllerProvider).value?.username, 'dana');
    });

    test(
      'changePassword: a wrong password is thrown, still logged in',
      () async {
        await loggedIn({
          'CHANGE_PASSWORD': (_) => apiError(201, 'INVALID_CREDENTIALS'),
        });
        await expectLater(
          controller().changePassword('wrong', 'NewPass456'),
          throwsA(isA<ApiException>().having((e) => e.code, 'code', 201)),
        );
        expect(tokens.token, 'saved');
        expect(container.read(authControllerProvider).value, isNotNull);
      },
    );

    test('deleteAccount: sends the password, then logged out', () async {
      await loggedIn({'DELETE_ACCOUNT': (_) => {}});
      await controller().deleteAccount('MyPass123');

      expect(api.calls.last.payload, {'password': 'MyPass123'});
      expect(tokens.token, isNull);
      expect(api.sessionToken, isNull);
      expect(container.read(authControllerProvider).value, isNull);
    });

    test('deleteAccount: a wrong password changes nothing', () async {
      await loggedIn({
        'DELETE_ACCOUNT': (_) => apiError(201, 'INVALID_CREDENTIALS'),
      });
      await expectLater(
        controller().deleteAccount('wrong'),
        throwsA(isA<ApiException>()),
      );
      expect(tokens.token, 'saved');
      expect(container.read(authControllerProvider).value, isNotNull);
    });

    test('a session error (205): logged out, and thrown', () async {
      await loggedIn({
        'CHANGE_PASSWORD': (_) => apiError(205, 'SESSION_INVALID'),
      });
      await expectLater(
        controller().changePassword('OldPass123', 'NewPass456'),
        throwsA(isA<ApiException>()),
      );
      expect(tokens.token, isNull);
      expect(container.read(authControllerProvider).value, isNull);
    });
  });

  group('SecureTokenStore', () {
    test('saves, reads and deletes the token', () async {
      FlutterSecureStorage.setMockInitialValues({}); // no real phone in tests
      const store = SecureTokenStore();

      expect(await store.readToken(), isNull);
      await store.saveToken('abc');
      expect(await store.readToken(), 'abc');
      await store.deleteToken();
      expect(await store.readToken(), isNull);
    });
  });
}
