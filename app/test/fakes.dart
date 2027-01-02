// Shared test helpers: a fake server, an in-memory token store,
// pumpApp to run the whole app with them, and a small fake world map.
// (No _test in the name, so it is not run as a test file itself.)
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/main.dart';
import 'package:tripshare/map/world_map_data.dart';
import 'package:tripshare/network/api_client.dart';
import 'package:tripshare/providers.dart';
import 'package:tripshare/storage/secure_token_store.dart';

typedef Json = Map<String, dynamic>;

/// A request the fake received, with the token it carried.
typedef Call = ({String action, Json payload, String? token});

/// Answers one action: returns the data (or a Future of it, to test a slow
/// answer), or throws ApiException / ApiConnectionException.
typedef Handler = FutureOr<Json> Function(Json payload);

/// Answers requests from [handlers] instead of a server.
/// `implements` + noSuchMethod: only what the controller uses is written.
class FakeApiClient implements ApiClient {
  final Map<String, Handler> handlers;
  final List<Call> calls = [];

  @override
  String? sessionToken;

  FakeApiClient(this.handlers);

  @override
  Future<Json> send(String action, [Json payload = const {}]) async {
    calls.add((action: action, payload: payload, token: sessionToken));
    final handler = handlers[action];
    if (handler == null) throw StateError('unexpected $action');
    return await handler(payload);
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
Json profileOk(Json _) => profileJson();

/// A GET_MY_PROFILE answer for dana; each part can be changed.
Json profileJson({
  String displayName = 'dana',
  String accountType = 'public',
  String? bio,
  int trips = 0,
  int followers = 0,
  int following = 0,
  List<String> visited = const [],
}) => {
  'profile': {
    ...userJson,
    'display_name': displayName,
    'account_type': accountType,
    'bio': bio,
    'profile_photo_id': null,
  },
  'counts': {'trips': trips, 'followers': followers, 'following': following},
  'visited_countries': visited,
};

Never apiError(int code, String name) => throw ApiException(code, name, name);
Never offline() => throw const ApiConnectionException("Can't reach the server");

/// The whole app (router + screens + controllers) with a fake server and
/// the small fake world map (so no test loads the real 614 KB file).
Future<FakeApiClient> pumpApp(
  WidgetTester tester,
  Map<String, Handler> handlers, {
  String? savedToken,
}) async {
  final api = FakeApiClient(handlers);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        apiClientProvider.overrideWithValue(api),
        tokenStoreProvider.overrideWithValue(MemoryTokenStore(savedToken)),
        worldMapProvider.overrideWith((ref) => fakeWorldMap()),
      ],
      child: const TripShareApp(),
    ),
  );
  await tester.pumpAndSettle();
  return api;
}

/// A square ring from (lon1, lat1) to (lon2, lat2), as world.json has it.
List<num> squareRing(num lon1, num lat1, num lon2, num lat2) => [
  lon1, lat1, lon2, lat1, lon2, lat2, lon1, lat2, lon1, lat1, //
];

/// A fake world of 4 countries (all on the equator but Noland):
///   BB Bigland    lon -60..0     a big square, left of the middle
///   CC Coastland  lon 10..70     a big square, right of the middle
///   DD Dotland    lon 100..100.5 too small for its name
///   (no code) Noland, far west   drawn, never lit
WorldMapData fakeWorldMap() {
  Json country(String? code, String name, List<num> ring, List<num> label) => {
    'code': code,
    'name': name,
    'label': label,
    'polygons': [
      [ring],
    ],
  };
  return WorldMapData.fromJson({
    'countries': [
      country('BB', 'Bigland', squareRing(-60, -30, 0, 30), [-30, 0]),
      country('CC', 'Coastland', squareRing(10, -30, 70, 30), [40, 0]),
      country('DD', 'Dotland', squareRing(100, 0, 100.5, 0.5), [100.2, 0.2]),
      country(null, 'Noland', squareRing(-150, 40, -120, 60), [-135, 50]),
    ],
  });
}
