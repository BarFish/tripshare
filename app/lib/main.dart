import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'network/api_client.dart';
import 'providers.dart';
import 'router.dart';
import 'theme.dart';

Future<void> main() async {
  // Needed before reading an asset (the CA certificate) in main().
  WidgetsFlutterBinding.ensureInitialized();
  registerLicenses();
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

/// Adds the licenses that aren't from a package to the licenses page
/// (About > View licenses). The packages' own licenses are added by
/// Flutter. The font's license (OFL) asks to be shipped with the font.
void registerLicenses() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Outfit font',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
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
