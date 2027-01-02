import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tripshare/controllers/auth_controller.dart';
import 'package:tripshare/controllers/profile_controller.dart';
import 'package:tripshare/models/profile.dart';
import 'package:tripshare/network/api_client.dart';
import 'package:tripshare/providers.dart';

import 'fakes.dart';

/// A fake UPDATE_PROFILE: the profile with the sent fields changed.
Json updateOk(Json payload) => {
  'profile': {...userJson, 'bio': null, 'profile_photo_id': null, ...payload},
};

void main() {
  late FakeApiClient api;
  late MemoryTokenStore tokens;
  late ProviderContainer container;

  /// Starts logged in (or out, with no token) and waits for the profile.
  Future<AsyncValue<Profile?>> start(
    Map<String, Json Function(Json)> handlers, {
    String? savedToken = 'saved',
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
    // Keep the provider alive, like the Profile screen does.
    container.listen(profileControllerProvider, (_, _) {});
    await container.read(authControllerProvider.future);
    await container.read(profileControllerProvider.future).catchError((_) {
      return null;
    });
    return container.read(profileControllerProvider);
  }

  ProfileController controller() =>
      container.read(profileControllerProvider.notifier);
  Profile profile() => container.read(profileControllerProvider).value!;
  String? authName() =>
      container.read(authControllerProvider).value?.displayName;
  int sent(String action) => api.calls.where((c) => c.action == action).length;

  group('loading', () {
    test('logged out: no profile, nothing sent', () async {
      final state = await start({}, savedToken: null);
      expect(state, const AsyncData<Profile?>(null));
      expect(api.calls, isEmpty);
    });

    test('logged in: the profile is loaded with the token', () async {
      final state = await start({'GET_MY_PROFILE': profileOk});
      expect(state.value!.user.username, 'dana');
      expect(state.value!.countryCount, 0);
      expect(api.calls.last.token, 'saved');
    });

    test('no connection: error, then Retry loads it', () async {
      var online = true; // the start-up check passes...
      final state = await start({
        'GET_MY_PROFILE': (p) => online ? profileOk(p) : offline(),
      });
      expect(state.hasValue, isTrue);

      online = false; // ...then the connection is lost
      await controller().loadProfile();
      expect(
        container.read(profileControllerProvider).error,
        isA<ApiConnectionException>(),
      );

      online = true;
      await controller().loadProfile();
      expect(profile().user.username, 'dana');
    });

    test('205 (password changed on another phone): logged out', () async {
      var revoked = false;
      await start({
        'GET_MY_PROFILE': (p) =>
            revoked ? apiError(205, 'SESSION_INVALID') : profileOk(p),
      });

      revoked = true;
      await controller().loadProfile();

      expect(container.read(authControllerProvider).value, isNull);
      expect(tokens.token, isNull);
      expect(api.sessionToken, isNull);
      expect(await container.read(profileControllerProvider.future), isNull);
      expect(container.read(profileControllerProvider).hasError, isFalse);
    });

    test('another user logs in: their profile is loaded', () async {
      await start({
        'GET_MY_PROFILE': profileOk,
        'LOGOUT': (_) => {},
        'LOGIN': (_) => {
          'session_token': 'noa-token',
          'user': {...userJson, 'user_id': 'noa-id', 'username': 'noa'},
        },
      });
      await container.read(authControllerProvider.notifier).logout();
      expect(await container.read(profileControllerProvider.future), isNull);

      await container
          .read(authControllerProvider.notifier)
          .login('noa@example.com', 'secret123');
      await container.read(profileControllerProvider.future);
      expect(api.calls.last.action, 'GET_MY_PROFILE');
      expect(api.calls.last.token, 'noa-token');
    });
  });

  group('updateProfile', () {
    test('sends both fields; the profile and the nav name change', () async {
      await start({'GET_MY_PROFILE': profileOk, 'UPDATE_PROFILE': updateOk});
      final loads = sent('GET_MY_PROFILE');

      await controller().updateProfile(displayName: 'Dana Levi', bio: 'Hi');

      expect(api.calls.last.payload, {
        'display_name': 'Dana Levi',
        'bio': 'Hi',
      });
      expect(profile().user.displayName, 'Dana Levi');
      expect(profile().bio, 'Hi');
      expect(authName(), 'Dana Levi');
      // The name change doesn't load the profile again.
      expect(sent('GET_MY_PROFILE'), loads);
    });

    test('the counts and countries are kept', () async {
      await start({
        'GET_MY_PROFILE': (_) => {
          ...profileOk({}),
          'counts': {'trips': 2, 'followers': 5, 'following': 1},
          'visited_countries': ['FR'],
        },
        'UPDATE_PROFILE': updateOk,
      });
      await controller().updateProfile(displayName: 'Dana', bio: '');

      expect(profile().counts.trips, 2);
      expect(profile().visitedCountries, {'FR'});
    });

    test('106: thrown to the screen, nothing changes', () async {
      await start({
        'GET_MY_PROFILE': profileOk,
        'UPDATE_PROFILE': (_) => apiError(106, 'VALIDATION_ERROR'),
      });

      await expectLater(
        controller().updateProfile(displayName: 'x' * 60, bio: ''),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 106)),
      );
      expect(profile().user.displayName, 'dana');
      expect(authName(), 'dana');
    });

    test('offline: thrown, nothing changes, still logged in', () async {
      await start({
        'GET_MY_PROFILE': profileOk,
        'UPDATE_PROFILE': (_) => offline(),
      });

      await expectLater(
        controller().updateProfile(displayName: 'Dana Levi', bio: ''),
        throwsA(isA<ApiConnectionException>()),
      );
      expect(profile().user.displayName, 'dana');
      expect(tokens.token, 'saved');
    });

    test('205: thrown and logged out', () async {
      await start({
        'GET_MY_PROFILE': profileOk,
        'UPDATE_PROFILE': (_) => apiError(205, 'SESSION_INVALID'),
      });

      await expectLater(
        controller().updateProfile(displayName: 'Dana', bio: ''),
        throwsA(isA<ApiException>()),
      );
      expect(container.read(authControllerProvider).value, isNull);
      expect(tokens.token, isNull);
      expect(await container.read(profileControllerProvider.future), isNull);
    });
  });

  group('setAccountType', () {
    test('private: sends "private"; the profile and user change', () async {
      await start({'GET_MY_PROFILE': profileOk, 'UPDATE_PROFILE': updateOk});

      await controller().setAccountType(private: true);

      expect(api.calls.last.payload, {'account_type': 'private'});
      expect(profile().isPrivate, isTrue);
      expect(
        container.read(authControllerProvider).value!.accountType,
        'private',
      );

      await controller().setAccountType(private: false);
      expect(api.calls.last.payload, {'account_type': 'public'});
      expect(profile().isPrivate, isFalse);
    });

    test('an error is thrown and the account stays public', () async {
      await start({
        'GET_MY_PROFILE': profileOk,
        'UPDATE_PROFILE': (_) => offline(),
      });

      await expectLater(
        controller().setAccountType(private: true),
        throwsA(isA<ApiConnectionException>()),
      );
      expect(profile().isPrivate, isFalse);
    });
  });

  test('update before the profile is loaded: StateError', () async {
    await start({}, savedToken: null);
    expect(
      () => controller().updateProfile(displayName: 'Dana', bio: ''),
      throwsStateError,
    );
  });
}
