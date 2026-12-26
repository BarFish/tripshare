import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the session token is kept between app starts.
/// An interface, so tests can use a simple in-memory version.
abstract class TokenStore {
  Future<String?> readToken();
  Future<void> saveToken(String token);
  Future<void> deleteToken();
}

/// Keeps the token in flutter_secure_storage: on Android it is encrypted
/// with a key held by the Android Keystore, and other apps can't read it.
class SecureTokenStore implements TokenStore {
  static const String _key = 'session_token';

  final FlutterSecureStorage _storage;

  const SecureTokenStore([this._storage = const FlutterSecureStorage()]);

  @override
  Future<String?> readToken() => _storage.read(key: _key);

  @override
  Future<void> saveToken(String token) =>
      _storage.write(key: _key, value: token);

  @override
  Future<void> deleteToken() => _storage.delete(key: _key);
}
