import 'package:flutter/material.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';

import '../theme.dart';

/// The TripShare logo: a blue rounded square with a white airplane,
/// then the name in bold Outfit. Everything scales with [size].
/// If the space is narrower than the logo, the whole logo shrinks to fit
/// (FittedBox) instead of overflowing.
class TripShareLogo extends StatelessWidget {
  /// The height of the blue square.
  final double size;

  const TripShareLogo({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: AppColors.blue,
              borderRadius: BorderRadius.circular(size * 0.3),
            ),
            child: Icon(
              PhosphorIconsFill.airplaneTilt,
              color: Colors.white,
              size: size * 0.6,
            ),
          ),
          SizedBox(width: size * 0.25),
          Text(
            'TripShare',
            style: TextStyle(
              fontSize: size * 0.7,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
