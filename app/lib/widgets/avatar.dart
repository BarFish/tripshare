import 'package:flutter/material.dart';

import '../theme.dart';

/// A user's round picture. Until profile photos exist (their own feature),
/// it is a blue circle with the first letter of the name.
class Avatar extends StatelessWidget {
  final String name;
  final double size;

  const Avatar({super.key, required this.name, this.size = 40});

  /// The first letter, as a capital; "?" for an empty name.
  /// `characters` counts what a person sees as one letter, so a name that
  /// starts with an emoji or an accented letter isn't cut in half.
  static String initialOf(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: AppColors.blue,
        shape: BoxShape.circle,
      ),
      child: Text(
        initialOf(name),
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.45,
          fontWeight: FontWeight.w600,
          height: 1,
        ),
      ),
    );
  }
}
