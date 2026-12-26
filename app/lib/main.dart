import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'network/api_client.dart';
import 'providers.dart';
import 'router.dart';
import 'theme.dart';

Future<void> main() async {
  // Needed before reading an asset (the CA certificate) in main().
  WidgetsFlutterBinding.ensureInitialized();
  final api = await ApiClient.fromConfig();

  // ProviderScope holds the app's Riverpod state; the override gives every
  // part of the app the same ApiClient.
  runApp(
    ProviderScope(
      overrides: [apiClientProvider.overrideWithValue(api)],
      child: const TripShareApp(),
    ),
  );
}

class TripShareApp extends ConsumerWidget {
  const TripShareApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'TripShare',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      routerConfig: ref.watch(routerProvider),
    );
  }
}
