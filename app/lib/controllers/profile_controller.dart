import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/profile.dart';
import '../models/user.dart';
import '../network/api_client.dart';
import '../network/error_codes.dart';
import '../providers.dart';
import 'auth_controller.dart';

/// My Profile (design §3.6, ProfileController).
///
/// The state is an `AsyncValue<Profile?>`:
///   loading      GET_MY_PROFILE was sent
///   data(p)      the profile
///   data(null)   nobody is logged in (nothing is sent)
///   error        it couldn't be loaded → an error message + Retry
final profileControllerProvider =
    AsyncNotifierProvider<ProfileController, Profile?>(ProfileController.new);

class ProfileController extends AsyncNotifier<Profile?> {
  late ApiClient _api;
  late AuthController _auth;

  /// How many times build ran. A request that started before a new build
  /// (another user, or logged out) must not write its old answer.
  int _builds = 0;

  @override
  Future<Profile?> build() {
    _builds++;
    _api = ref.watch(apiClientProvider);
    _auth = ref.watch(authControllerProvider.notifier);
    // Load again only when another user logs in or out, not when
    // userChanged gives AuthController a new name.
    final userId = ref.watch(
      authControllerProvider.select((auth) => auth.valueOrNull?.userId),
    );
    if (userId == null) return Future.value(null);
    return _fetch();
  }

  /// Load the profile again (the Retry button).
  Future<void> loadProfile() async {
    final builds = _builds;
    state = const AsyncLoading();
    final result = await AsyncValue.guard(_fetch);
    if (_builds == builds) state = result;
  }

  /// Edit Profile's Save. Both fields are sent; an empty bio clears it.
  /// Errors (e.g. 106) are thrown to the screen; the profile stays as it was.
  Future<void> updateProfile({
    required String displayName,
    required String bio,
  }) => _update({'display_name': displayName, 'bio': bio});

  /// The Private account switch. Errors are thrown to the screen, which
  /// puts the switch back.
  Future<void> setAccountType({required bool private}) =>
      _update({'account_type': private ? User.private : User.public});

  Future<Profile> _fetch() async =>
      Profile.fromJson(await _send('GET_MY_PROFILE'));

  Future<void> _update(Map<String, dynamic> changes) async {
    final current = state.valueOrNull;
    if (current == null) throw StateError('The profile is not loaded');
    final builds = _builds;

    final data = await _send('UPDATE_PROFILE', changes);
    if (_builds != builds) return; // another user by now
    final updated = current.withProfileJson(data['profile']);
    state = AsyncData(updated);
    _auth.userChanged(updated.user); // checks it is the same user
  }

  /// Sends a request; if the session has ended, logs out, then rethrows.
  ///
  /// Only fields are used after the await, never `ref`: Riverpod doesn't
  /// allow ref calls once the logged-in user has changed.
  Future<Map<String, dynamic>> _send(
    String action, [
    Map<String, dynamic> payload = const {},
  ]) async {
    try {
      return await _api.send(action, payload);
    } on ApiException catch (e) {
      if (ErrorCodes.isSessionError(e.code)) await _auth.sessionEnded();
      rethrow;
    }
  }
}
