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

    expect(find.text('TripShare'), findsOneWidget);

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme!.colorScheme.primary, brandBlue);
    expect(app.theme!.scaffoldBackgroundColor, Colors.white);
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
}
