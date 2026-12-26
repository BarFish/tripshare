import 'package:flutter/material.dart';

/// One page for every tab that isn't built yet: the tab name on top and
/// "In development" in the center.
class InDevelopmentPage extends StatelessWidget {
  final String title;

  const InDevelopmentPage({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: const Center(child: InDevelopmentLabel()),
    );
  }
}

/// The gray "In development" text (also used on Profile).
class InDevelopmentLabel extends StatelessWidget {
  const InDevelopmentLabel({super.key});

  @override
  Widget build(BuildContext context) {
    return Text(
      'In development',
      style: TextStyle(color: Colors.grey.shade600),
    );
  }
}
