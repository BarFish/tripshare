import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:tripshare/config.dart';
import 'package:tripshare/main.dart';
import 'package:tripshare/providers.dart';
import 'package:tripshare/theme.dart';

import 'fakes.dart';

void main() {
  testWidgets('app starts with the TripShare theme', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          apiClientProvider.overrideWithValue(FakeApiClient({})),
          tokenStoreProvider.overrideWithValue(MemoryTokenStore()),
        ],
        child: const TripShareApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Logged out: the first page is Welcome.
    expect(find.widgetWithText(FilledButton, 'Get started'), findsOneWidget);

    final theme = tester.widget<MaterialApp>(find.byType(MaterialApp)).theme!;
    expect(theme.colorScheme.primary, AppColors.blue);
    expect(theme.scaffoldBackgroundColor, Colors.white);
    expect(theme.textTheme.bodyMedium!.fontFamily, 'Outfit');
    expect(theme.textTheme.headlineMedium!.fontFamily, 'Outfit');
  });

  test('default server address is the emulator host, port 8443', () {
    expect(AppConfig.serverHost, '10.0.2.2');
    expect(AppConfig.serverPort, 8443);
  });

  testWidgets('CA certificate is bundled as an asset', (tester) async {
    final pem = await rootBundle.loadString(AppConfig.caCertAsset);
    expect(pem, startsWith('-----BEGIN CERTIFICATE-----'));
    expect(pem, isNot(contains('PRIVATE KEY')));
  });

  testWidgets('the Outfit font is bundled in 4 weights', (tester) async {
    // FontManifest.json is the list of fonts Flutter put into the app.
    final manifest =
        jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
    final outfit = manifest.firstWhere((font) => font['family'] == 'Outfit');
    final weights = [for (final file in outfit['fonts']) file['weight']];
    expect(weights, unorderedEquals([400, 500, 600, 700]));

    final regular = await rootBundle.load('assets/fonts/Outfit-Regular.ttf');
    // A TrueType file starts with the bytes 00 01 00 00.
    expect(regular.buffer.asUint8List(0, 4), [0, 1, 0, 0]);
  });
}
