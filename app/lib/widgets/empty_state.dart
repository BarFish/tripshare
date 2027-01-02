import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme.dart';

/// The message of a page or tab with nothing to show (design §5.3): an icon
/// in a pale blue circle, a title, a gray line, and maybe a button.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  /// A button under the message (e.g. Retry), or null for none.
  final Widget? action;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });

  /// For a part of the app that isn't built yet.
  const EmptyState.inDevelopment({super.key})
    : icon = PhosphorIconsRegular.hammer,
      title = 'In development',
      message = 'This part of TripShare is coming soon.',
      action = null;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.blue.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: AppColors.blue, size: 32),
          ),
          const SizedBox(height: 16),
          Text(title, textAlign: TextAlign.center, style: text.titleMedium),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: AppColors.gray),
          ),
          if (action != null) ...[const SizedBox(height: 20), action!],
        ],
      ),
    );
  }
}

/// A small pill button for an [EmptyState]: only as wide as its text,
/// not the full width of the page like the form buttons.
/// [light]: pale blue with blue text (a next step, not the main action).
ButtonStyle compactButtonStyle({bool light = false}) => FilledButton.styleFrom(
  minimumSize: const Size(0, 44),
  padding: const EdgeInsets.symmetric(horizontal: 24),
  backgroundColor: light ? AppColors.blue.withValues(alpha: 0.1) : null,
  foregroundColor: light ? AppColors.blue : null,
);

/// For a button whose feature isn't built yet: a short message at the
/// bottom of the screen, e.g. "Share profile is in development".
void showInDevelopment(BuildContext context, String feature) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar() // tapping again doesn't queue another one
    ..showSnackBar(
      SnackBar(
        content: Text('$feature is in development'),
        behavior: SnackBarBehavior.floating,
      ),
    );
}
