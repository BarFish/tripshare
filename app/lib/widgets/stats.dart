import 'package:flutter/material.dart';

import '../theme.dart';

/// A number above its label ("12" over "Trips"), as on the profile.
class Stat extends StatelessWidget {
  final String value;
  final String label;

  const Stat({super.key, required this.value, required this.label});

  /// "1 Trip" but "0 Trips" and "2 Trips".
  static String plural(int count, String one, String many) =>
      count == 1 ? one : many;

  @override
  Widget build(BuildContext context) {
    // A screen reader reads the two lines as one: "12 Trips".
    return MergeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: AppColors.gray),
          ),
        ],
      ),
    );
  }
}

/// "N Countries" and "N% of the world", under the map.
class MapStats extends StatelessWidget {
  final int countries;
  final int percent;

  const MapStats({super.key, required this.countries, required this.percent});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        Stat(
          value: '$countries',
          label: Stat.plural(countries, 'Country', 'Countries'),
        ),
        Stat(value: '$percent%', label: 'of the world'),
      ],
    );
  }
}
