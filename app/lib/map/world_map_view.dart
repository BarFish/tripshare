import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'world_map_data.dart';
import 'world_map_painter.dart';

/// The dark world map, with the [visited] countries glowing.
///
/// interactive: false (the profile card): the whole map, no gestures,
///   no names.
/// interactive: true (the full-page map): pinch to zoom 1x-8x, drag to
///   move, and the names from 2.5x.
class WorldMapView extends ConsumerStatefulWidget {
  final Set<String> visited;
  final bool interactive;

  const WorldMapView({
    super.key,
    required this.visited,
    this.interactive = false,
  });

  @override
  ConsumerState<WorldMapView> createState() => _WorldMapViewState();
}

class _WorldMapViewState extends ConsumerState<WorldMapView> {
  /// InteractiveViewer writes the zoom and pan here; the painter reads it.
  final _zoomPan = TransformationController();
  final _labels = MapLabelCache();

  @override
  void dispose() {
    _zoomPan.dispose();
    _labels.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final map = ref.watch(worldMapProvider);
    final count = widget.visited.length;
    return Semantics(
      // What a screen reader says instead of the picture.
      label:
          'World map, ${count == 1 ? '1 country' : '$count countries'} '
          'visited',
      image: true,
      child: ColoredBox(
        color: MapColors.ocean,
        child: switch (map) {
          AsyncData(:final value) => _map(value),
          AsyncError() => const Center(
            child: Text(
              'Map not available',
              style: TextStyle(color: MapColors.label),
            ),
          ),
          _ => const SizedBox.expand(), // loading: only the ocean, briefly
        },
      ),
    );
  }

  Widget _map(WorldMapData data) {
    final painted = CustomPaint(
      painter: WorldMapPainter(
        map: data,
        visited: widget.visited,
        zoomPan: widget.interactive ? _zoomPan : null,
        labels: widget.interactive ? _labels : null,
      ),
      child: const SizedBox.expand(),
    );
    if (!widget.interactive) return painted;

    // InteractiveViewer only handles the fingers: its child is empty,
    // and the painter draws the map itself with the controller's matrix.
    // That keeps the borders, the glow and the names the same size in
    // pixels at every zoom.
    return Stack(
      fit: StackFit.expand,
      children: [
        painted,
        InteractiveViewer(
          transformationController: _zoomPan,
          minScale: minZoom,
          maxScale: maxZoom,
          child: const SizedBox.expand(),
        ),
      ],
    );
  }
}
