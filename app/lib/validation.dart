/// The same input rules as the server (server/services/validation.py), so
/// most mistakes are shown at once, without a round trip. The server still
/// checks everything: the app's checks are only for comfort, not security.
///
/// Each function is a TextFormField validator: null = fine, else the message.
/// Lengths use runes (Unicode code points), as Python's len() does.
library;

final _usernamePattern = RegExp(r'^[A-Za-z0-9_.]{3,30}$');
final _whitespace = RegExp(r'\s');
final _edgeDots = RegExp(r'^\.+|\.+$');
final _letter = RegExp(r'\p{L}', unicode: true);
final _digit = RegExp(r'\p{Nd}', unicode: true);

String? validateUsername(String? value) {
  if (!_usernamePattern.hasMatch(value ?? '')) {
    return '3-30 characters: letters, digits, _ and .';
  }
  return null;
}

String? validateEmail(String? value) {
  final email = value ?? '';
  final parts = email.split('@');
  final valid =
      email.runes.length <= 255 &&
      !_whitespace.hasMatch(email) &&
      parts.length == 2 && // exactly one @
      parts[0].isNotEmpty &&
      parts[1].replaceAll(_edgeDots, '').contains('.');
  return valid ? null : 'Enter a valid email address';
}

String? validatePassword(String? value) {
  final password = value ?? '';
  final length = password.runes.length;
  final valid =
      length >= 8 &&
      length <= 128 &&
      _letter.hasMatch(password) &&
      _digit.hasMatch(password);
  return valid ? null : '8-128 characters, with a letter and a digit';
}

/// For the login form: only "is it filled in" (no rules, nothing to reveal).
String? Function(String?) notEmpty(String message) =>
    (value) => (value == null || value.isEmpty) ? message : null;
