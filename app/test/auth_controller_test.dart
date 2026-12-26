import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/controllers/auth_controller.dart';
import 'package:tripshare/models/user.dart';
import 'package:tripshare/network/api_client.dart';
import 'package:tripshare/providers.dart';
import 'package:tripshare/storage/secure_token_store.dart';

typedef Json = Map<String, dynamic>;

/// A request the fake received, with the token it carried.
typedef Call = ({String action, Json payload, String? token});

/// Answers requests from [handlers] instead of a server.
/// A handler returns the data, or throws ApiException / ApiConnectionException.
/// `implements` + noSuchMethod: only what the controller uses is written.
class FakeApiClient implements ApiClient {
  final Map<String, Json Function(Json payload)> handlers;
  final List<Call> calls = [];

  @override
  String? sessionToken;

  FakeApiClient(this.handlers);

  @override
  Future<Json> send(String action, [Json payload = const {}]) async {
    calls.add((action: action, payload: payload, token: sessionToken));
    final handler = handlers[action];
    if (handler == null) throw StateError('unexpected $action');
    return handler(payload);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class MemoryTokenStore implements TokenStore {
  String? token;
  MemoryTokenStore([this.token]);

  @override
  Future<String?> readToken() async => token;
  @override
  Future<void> saveToken(String value) async => token = value;
  @override
  Future<void> deleteToken() async => token = null;
}

const userJson = {
  'user_id': '6f1c0d2e-0000-4000-8000-000000000001',
  'username': 'dana',
  'display_name': 'dana',
  'account_type': 'PUBLIC',
};

Json loginOk(Json _) => {'session_token': 'new-token', 'user': userJson};
Json profileOk(Json _) => {
  'profile': {...userJson, 'bio': null, 'profile_photo_id': null},
};

Never fail(int code, String name) => throw ApiException(code, name, name);
Never offline() => throw const ApiConnectionException("Can't reach the server");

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
          'GET_MY_PROFILE': (_) => fail(code, name),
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
      await start({'LOGIN': (_) => fail(201, 'INVALID_CREDENTIALS')});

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
      await start({'REGISTER': (_) => fail(202, 'EMAIL_EXISTS')});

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
      expect(user.accountType, 'PUBLIC');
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
