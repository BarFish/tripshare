import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme.dart';

/// The round white "<" button at the top left of a page (login_1.png).
class RoundBackButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const RoundBackButton({super.key, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Back',
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.ink,
        fixedSize: const Size(44, 44),
      ),
      icon: const Icon(PhosphorIconsRegular.caretLeft, size: 20),
    );
  }
}
