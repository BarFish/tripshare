/// The logged-in user, as LOGIN's `user` and GET_MY_PROFILE's `profile`
/// send it. Extra fields (bio...) are ignored here; Profile reads them.
class User {
  final String userId;
  final String username;
  final String displayName;
  final String accountType; // [public] or [private]

  /// The values of account_type, as the server stores them.
  static const String public = 'public';
  static const String private = 'private';

  const User({
    required this.userId,
    required this.username,
    required this.displayName,
    required this.accountType,
  });

  /// A private account: the lock next to the username.
  bool get isPrivate => accountType == private;

  /// Throws [FormatException] if a field is missing or not text,
  /// so a bad answer never becomes a half-filled user.
  factory User.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const FormatException('User: not an object');
    }
    String text(String field) {
      final value = json[field];
      if (value is! String) throw FormatException('User: bad $field');
      return value;
    }

    return User(
      userId: text('user_id'),
      username: text('username'),
      displayName: text('display_name'),
      accountType: text('account_type'),
    );
  }
}
