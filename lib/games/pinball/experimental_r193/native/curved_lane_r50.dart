import 'dart:math' as m;

import 'transfer_lane_r49.dart';
import 'spatial.dart';
import 'table_geometry_gate.dart';

/// Faceted, continuous virtual pinball channel; mirrored turn.
class CurvedLane extends TransferLane {
  final double bend;
  CurvedLane({this.bend = 0.003, super.descent}) {
    if (!bend.isFinite || bend.abs() > .01) throw ArgumentError('bend');
  }
  double center(double x) => x <= 60 ? 0 : bend * (x - 60) * (x - 60);
  double tangent(double x) => x <= 60 ? 0 : 2 * bend * (x - 60);
  @override
  V point(double x, double y, double z) {
    final t = tangent(x), n = m.sqrt(1 + t * t);
    final h = x <= 50 ? 0.0 : -(x - 50) * descent;
    return world(V(x - y * t / n, center(x) + y / n, z + h));
  }

  List<double> get stations => [
    -10,
    50,
    60,
    80,
    100,
    120,
    140,
    160,
    180,
    200,
    220,
  ];
  @override
  List<Triangle> get faces {
    final fs = super.faces
        .where((f) => f.partId.startsWith('seat-lip:'))
        .toList();
    void quad(String id, V a, V b, V c, V d, double r, double friction) {
      fs.add(Triangle('$id-a', a, b, c, r, friction: friction, partId: id));
      fs.add(Triangle('$id-b', a, c, d, r, friction: friction, partId: id));
    }

    final s = stations;
    for (var i = 0; i < s.length - 1; i++) {
      final a = s[i], b = s[i + 1];
      quad(
        'curve-floor:$i',
        point(a, -15, 0),
        point(b, -15, 0),
        point(b, 15, 0),
        point(a, 15, 0),
        0,
        .3,
      );
      for (final y in [-15.0, 15.0]) {
        quad(
          'curve-wall:$i:$y',
          point(a, y, 0),
          point(b, y, 0),
          point(b, y, 25),
          point(a, y, 25),
          .2,
          .1,
        );
      }
    }
    return fs;
  }

  @override
  List<RouteContract> get routes {
    final s = [25.0, ...stations.skip(1).take(stations.length - 2)];
    return [
      RouteContract(
        'curved-transfer',
        s.map((x) => point(x, 0, 10.15)).toList(),
        [
          for (var i = 0; i < s.length - 1; i++)
            {
              for (
                var j = m.max(0, i - 1);
                j <= m.min(stations.length - 2, i + 1);
                j++
              )
                'curve-floor:$j',
            },
        ],
      ),
    ];
  }
}
