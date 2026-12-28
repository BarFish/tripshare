import 'package:flutter/material.dart';

import '../theme.dart';

/// The pale blue gradient behind Welcome, Login, Register and Splash
/// (from login_1.png). It fills the whole screen, also behind the status bar.
class PaleBackground extends StatelessWidget {
  final Widget child;

  const PaleBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.paleTop, AppColors.paleBottom],
        ),
      ),
      child: SizedBox.expand(child: child),
    );
  }
}
