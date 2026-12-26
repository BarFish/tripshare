/// The server error codes the app reacts to (design §4.7).
class ErrorCodes {
  static const int validationError = 106;
  static const int invalidCredentials = 201;
  static const int emailExists = 202;
  static const int usernameExists = 203;
  static const int sessionRequired = 204;
  static const int sessionInvalid = 205;
  static const int sessionExpired = 206;

  /// The saved token is missing, unknown, revoked or expired:
  /// delete it and go to Login (design §5.3).
  static bool isSessionError(int code) =>
      code == sessionRequired ||
      code == sessionInvalid ||
      code == sessionExpired;
}
