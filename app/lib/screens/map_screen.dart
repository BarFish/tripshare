import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../controllers/profile_controller.dart';
import '../map/world_map_painter.dart';
import '../map/world_map_view.dart';
import '../models/profile.dart';
import '../widgets/round_back_button.dart';
import '../widgets/stats.dart';

/// The full-page map, opened by tapping the map card on My Profile.
/// The dark map fills the page (pinch 1x-8x, drag, names from 2.5x), with
/// a back button on top and the stats in a white sheet at the bottom.
/// No nav bar.
class MapScreen extends ConsumerWidget {
  const MapScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The profile is already loaded: this page opens from its card.
    final profile = ref.watch(profileControllerProvider).valueOrNull;

    // Light status bar icons (clock, battery) on the dark page.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: MapColors.ocean,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The map fills the space above the sheet, so zoom and pan
            // stop exactly at the sheet's edge.
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: WorldMapView(
                      visited: profile?.visitedCountries ?? const {},
                      interactive: true,
                    ),
                  ),
                  SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: RoundBackButton(onPressed: () => context.pop()),
                    ),
                  ),
                ],
              ),
            ),
            if (profile != null) _StatsSheet(profile: profile),
          ],
        ),
      ),
    );
  }
}

/// The white sheet with rounded top corners: "N Countries", "N% of the world".
class _StatsSheet extends StatelessWidget {
  final Profile profile;

  const _StatsSheet({required this.profile});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false, // only above Android's bottom buttons/gesture bar
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          child: MapStats(
            countries: profile.countryCount,
            percent: profile.worldPercent,
          ),
        ),
      ),
    );
  }
}
