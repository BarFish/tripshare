import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'network/api_client.dart';
import 'storage/secure_token_store.dart';

/// The one ApiClient of the app. main() creates it (it needs the CA file)
/// and puts it in with an override; tests put in a fake.
final apiClientProvider = Provider<ApiClient>(
  (ref) => throw UnimplementedError('apiClientProvider is set in main()'),
);

final tokenStoreProvider = Provider<TokenStore>(
  (ref) => const SecureTokenStore(),
);
