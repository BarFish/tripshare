import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme.dart';

/// One page for every tab that isn't built yet: the tab name on top and an
/// "In development" message in the center.
class InDevelopmentPage extends StatelessWidget {
  final String title;

  const InDevelopmentPage({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // A pale blue circle with a hammer.
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppColors.blue.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    PhosphorIconsRegular.hammer,
                    color: AppColors.blue,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 16),
                Text('In development', style: text.titleMedium),
                const SizedBox(height: 6),
                Text(
                  'This part of TripShare is coming soon.',
                  textAlign: TextAlign.center,
                  style: text.bodyMedium?.copyWith(color: AppColors.gray),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The gray "In development" text (used on Profile until step 10).
class InDevelopmentLabel extends StatelessWidget {
  const InDevelopmentLabel({super.key});

  @override
  Widget build(BuildContext context) {
    return const Text(
      'In development',
      style: TextStyle(color: AppColors.gray),
    );
  }
}
