import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'network/api_client.dart';
import 'providers.dart';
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

class TripShareApp extends StatelessWidget {
  const TripShareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TripShare',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      // Temporary start page; the router and real screens come in step 13.
      home: const ServerCheckPage(),
    );
  }
}

/// TEMPORARY (step 11 check, removed in step 13): sends LOGIN with a wrong
/// password and shows the answer. Expected: "201 INVALID_CREDENTIALS".
class ServerCheckPage extends StatefulWidget {
  const ServerCheckPage({super.key});

  @override
  State<ServerCheckPage> createState() => _ServerCheckPageState();
}

class _ServerCheckPageState extends State<ServerCheckPage> {
  String _result = '';
  bool _busy = false;

  Future<void> _check() async {
    setState(() => _busy = true);
    final client = await ApiClient.fromConfig();
    String result;
    try {
      await client.send('LOGIN', {
        'email': 'nobody@example.com',
        'password': 'wrongpass1',
      });
      result = 'Unexpected: login succeeded';
    } on ApiException catch (e) {
      result = 'Server answered: ${e.code} ${e.name}';
    } on ApiConnectionException catch (e) {
      result = 'No answer: ${e.message}';
    } finally {
      client.close();
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _result = result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              'TripShare',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 32),
            FilledButton(
              onPressed: _busy ? null : _check,
              child: const Text('Check server'),
            ),
            const SizedBox(height: 16),
            Text(_result, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
