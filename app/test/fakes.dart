// Shared test helpers: a fake server, an in-memory token store, and
// pumpApp to run the whole app with them.
// (No _test in the name, so it is not run as a test file itself.)
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/main.dart';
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
  'account_type': 'public',
};

Json loginOk(Json _) => {'session_token': 'new-token', 'user': userJson};
Json profileOk(Json _) => {
  'profile': {...userJson, 'bio': null, 'profile_photo_id': null},
  'counts': {'trips': 0, 'followers': 0, 'following': 0},
  'visited_countries': <String>[],
};

Never apiError(int code, String name) => throw ApiException(code, name, name);
Never offline() => throw const ApiConnectionException("Can't reach the server");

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
