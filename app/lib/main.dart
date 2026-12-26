import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'theme.dart';

void main() {
  // ProviderScope holds the app's Riverpod state (the logged-in user, later).
  runApp(const ProviderScope(child: TripShareApp()));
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
      home: const Scaffold(
        body: Center(child: Text('TripShare')),
      ),
    );
  }
}
