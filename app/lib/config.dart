/// Where the app finds the API server.
///
/// The defaults fit the Android emulator: 10.0.2.2 is the emulator's name
/// for the computer it runs on. For a real phone, pass the laptop's address:
///   flutter run --dart-define=SERVER_HOST=192.168.1.20
class AppConfig {
  static const String serverHost = String.fromEnvironment(
    'SERVER_HOST',
    defaultValue: '10.0.2.2',
  );

  static const int serverPort = int.fromEnvironment(
    'SERVER_PORT',
    defaultValue: 8443,
  );

  /// The CA certificate the app trusts (and nothing else).
  static const String caCertAsset = 'assets/certs/ca.crt';

  /// Shown in About. The same as `version:` in pubspec.yaml (a test
  /// checks that they match).
  static const String version = '1.0.0';
}
