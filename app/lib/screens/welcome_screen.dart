import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme.dart';
import '../widgets/pale_background.dart';
import 'auth_form.dart';

/// The first page for a logged-out user (welcome1.png, right):
/// a grid of travel photos, a title, "Get started" and a link to Log in.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  /// Below this height (e.g. a phone turned sideways) there is no room for
  /// the photos: the page shows only the text and buttons, and scrolls.
  static const minHeightForPhotos = 560.0;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bottom = [
      const SizedBox(height: 28),
      Text(
        'Share every trip\nwith your friends',
        textAlign: TextAlign.center,
        style: text.headlineMedium?.copyWith(fontSize: 30),
      ),
      const SizedBox(height: 10),
      Text(
        'Plan, share and relive your adventures.',
        textAlign: TextAlign.center,
        style: text.bodyLarge?.copyWith(color: AppColors.gray),
      ),
      const SizedBox(height: 28),
      FilledButton(
        onPressed: () => context.go('/welcome/register'),
        child: const Text('Get started'),
      ),
      const SizedBox(height: 8),
      AuthSwitchLink(
        question: 'Already have an account?',
        action: 'Log in',
        onPressed: () => context.go('/welcome/login'),
      ),
    ];

    return Scaffold(
      body: PaleBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: LayoutBuilder(
                  builder: (context, size) {
                    if (size.maxHeight < minHeightForPhotos) {
                      return SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: bottom,
                        ),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // The photos take the space the text doesn't need.
                        const Expanded(child: WelcomePhotoGrid()),
                        ...bottom,
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 6 rounded photos in 3 columns. The columns start at different heights
/// and the middle one is cut by the top edge, as in welcome1.png.
///
/// Each tile is (column, top, height); top and height are fractions of the
/// grid's height, so the grid fits any screen.
class WelcomePhotoGrid extends StatelessWidget {
  const WelcomePhotoGrid({super.key});

  static const _layout = [
    (0, 0.10, 0.50),
    (0, 0.63, 0.34),
    (1, -0.06, 0.40),
    (1, 0.37, 0.55),
    (2, 0.04, 0.44),
    (2, 0.51, 0.45),
  ];

  /// Tile 0 shows `welcome_1.jpg`, tile 1 `welcome_2.jpg`, and so on.
  static String photoPath(int i) => 'assets/welcome/welcome_${i + 1}.jpg';

  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, size) {
        final height = size.maxHeight;
        final columnWidth = (size.maxWidth - 2 * _gap) / 3;

        return Stack(
          clipBehavior: Clip.hardEdge, // cut what goes above the top
          children: [
            for (var i = 0; i < _layout.length; i++)
              Positioned(
                left: _layout[i].$1 * (columnWidth + _gap),
                top: _layout[i].$2 * height,
                width: columnWidth,
                height: _layout[i].$3 * height,
                child: _PhotoTile(photoPath(i)),
              ),
          ],
        );
      },
    );
  }
}

/// One rounded photo, cropped to fill its tile (the center is kept).
class _PhotoTile extends StatelessWidget {
  final String asset;

  const _PhotoTile(this.asset);

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: ColoredBox(
        // Pale blue under the photo while it decodes.
        color: AppColors.paleTop,
        child: Image.asset(
          asset,
          fit: BoxFit.cover,
          // Only decoration: screen readers skip it.
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}
