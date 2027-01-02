import 'package:flutter/material.dart';

import '../widgets/empty_state.dart';

/// One page for every tab that isn't built yet: the tab name on top and an
/// "In development" message in the center.
class InDevelopmentPage extends StatelessWidget {
  final String title;

  const InDevelopmentPage({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: const SafeArea(child: Center(child: EmptyState.inDevelopment())),
    );
  }
}
