import 'dart:math' as math;
import 'dart:ui';

/// The Equal Earth map projection (Šavrič, Patterson and Jenny, 2018):
/// longitude/latitude → a point on a flat map.
///
/// It is equal-area: every country keeps its true size compared to the
/// others (Greenland isn't huge, as on Web Mercator maps), and the map
/// still looks natural.
abstract final class EqualEarth {
  // The 4 coefficients of the formula, from the paper.
  static const double _a1 = 1.340264;
  static const double _a2 = -0.081106;
  static const double _a3 = 0.000893;
  static const double _a4 = 0.003796;
  static final double _m = math.sqrt(3) / 2;

  /// The whole map: x from -2.707 to 2.707 (longitude -180..180) and
  /// y from -1.317 (north pole) to 1.317 (south pole).
  static final Rect bounds = Rect.fromLTRB(
    -project(180, 0).dx,
    project(0, 90).dy,
    project(180, 0).dx,
    project(0, -90).dy,
  );

  /// [lon] and [lat] in degrees. The result is on a globe of radius 1,
  /// with y growing downwards as on the screen (north is up).
  static Offset project(double lon, double lat) {
    final lambda = lon * math.pi / 180;
    final phi = lat * math.pi / 180;
    // θ: a "parametric latitude" used by the formula.
    final theta = math.asin(_m * math.sin(phi));
    final t2 = theta * theta;
    final t6 = t2 * t2 * t2;

    final x =
        2 *
        math.sqrt(3) *
        lambda *
        math.cos(theta) /
        (3 * (_a1 + 3 * _a2 * t2 + t6 * (7 * _a3 + 9 * _a4 * t2)));
    final y = theta * (_a1 + _a2 * t2 + t6 * (_a3 + _a4 * t2));
    return Offset(x, -y); // the formula's y grows upwards
  }
}
