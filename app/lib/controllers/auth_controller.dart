import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/user.dart';
import '../network/api_client.dart';
import '../network/error_codes.dart';
import '../providers.dart';
import '../storage/secure_token_store.dart';

/// Who is logged in (design §3.6, AuthController).
///
/// The state is an `AsyncValue<User?>`:
///   loading      checking the saved token at start
///   data(null)   logged out → Login screen
///   data(user)   logged in → the tabs
///   error        no connection at start → "Can't reach the server" + Retry
final authControllerProvider = AsyncNotifierProvider<AuthController, User?>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<User?> {
  late ApiClient _api;
  late TokenStore _tokens;

  @override
  Future<User?> build() {
    _api = ref.watch(apiClientProvider);
    _tokens = ref.watch(tokenStoreProvider);
    return _restore();
  }

  /// The Retry button at start: check the saved token again.
  Future<void> restoreSession() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(_restore);
  }

  /// Logs in and saves the token. Errors (e.g. 201) are thrown to the
  /// Login screen; the state stays "logged out".
  Future<void> login(String email, String password) async {
    final data = await _api.send('LOGIN', {
      'email': email,
      'password': password,
    });
    final token = data['session_token'];
    if (token is! String) throw const FormatException('LOGIN: no token');
    final user = User.fromJson(data['user']);

    await _tokens.saveToken(token);
    _api.sessionToken = token;
    state = AsyncData(user);
  }

  /// Sign up, then log in with the same details (design §6.2).
  /// Errors (202, 203, 106) are thrown to the Register screen.
  Future<void> register(String username, String email, String password) async {
    await _api.send('REGISTER', {
      'username': username,
      'email': email,
      'password': password,
    });
    await login(email, password);
  }

  /// Logs out. The token is forgotten on the phone even when the server
  /// can't be reached; it then just expires on the server.
  Future<void> logout() async {
    try {
      await _api.send('LOGOUT');
    } on ApiException {
      // e.g. 205: the session was already gone.
    } on ApiConnectionException {
      // offline: log out locally anyway.
    }
    await _forgetToken();
    state = const AsyncData(null);
  }

  /// The profile changed (name, account type): the nav bar avatar and
  /// everything else that shows the user gets the new values.
  void userChanged(User user) {
    if (state.valueOrNull?.userId == user.userId) state = AsyncData(user);
  }

  /// Another request got 204/205/206 (e.g. the password was changed on
  /// another phone): forget the token and go to Welcome (design §5.3).
  Future<void> sessionEnded() async {
    await _forgetToken();
    state = const AsyncData(null);
  }

  /// Change password (Settings). The server logs out every *other* phone;
  /// this one stays logged in. Errors (201 wrong password, 106 a bad new
  /// password) are thrown to the page.
  Future<void> changePassword(String oldPassword, String newPassword) =>
      _sendLoggedIn('CHANGE_PASSWORD', {
        'old_password': oldPassword,
        'new_password': newPassword,
      });

  /// Delete account (design §4.4), then forget the token: the router
  /// opens Welcome. A wrong password (201) is thrown and nothing changes.
  Future<void> deleteAccount(String password) async {
    await _sendLoggedIn('DELETE_ACCOUNT', {'password': password});
    await _forgetToken();
    state = const AsyncData(null);
  }

  /// Sends a request of a logged-in user. If the session has ended
  /// (204/205/206), logs out here too, then rethrows.
  Future<void> _sendLoggedIn(
    String action,
    Map<String, dynamic> payload,
  ) async {
    try {
      await _api.send(action, payload);
    } on ApiException catch (e) {
      if (ErrorCodes.isSessionError(e.code)) await sessionEnded();
      rethrow;
    }
  }

  /// At start: no token → logged out; a valid token → its user.
  /// A connection problem is thrown (→ error state, token kept for Retry).
  Future<User?> _restore() async {
    final token = await _tokens.readToken();
    if (token == null) return null;

    _api.sessionToken = token;
    try {
      final data = await _api.send('GET_MY_PROFILE');
      return User.fromJson(data['profile']);
    } on ApiException catch (e) {
      if (!ErrorCodes.isSessionError(e.code)) rethrow;
      await _forgetToken(); // revoked or expired: back to Login
      return null;
    }
  }

  Future<void> _forgetToken() async {
    _api.sessionToken = null;
    await _tokens.deleteToken();
  }
}
