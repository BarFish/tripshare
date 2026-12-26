import '../network/api_client.dart';
import '../network/error_codes.dart';

/// The general message a form shows for an error it has no field for.
String generalErrorMessage(Object error) {
  if (error is ApiException) {
    if (error.code == ErrorCodes.invalidCredentials) {
      return 'Wrong email or password';
    }
    // e.g. 106: the server's message names the field and the rule.
    return error.message;
  }
  if (error is ApiConnectionException) {
    return "Can't reach the server. Try again.";
  }
  return 'Something went wrong. Try again.';
}
