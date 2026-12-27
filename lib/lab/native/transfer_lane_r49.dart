import 'seat_lane_r48.dart';
import 'spatial.dart';
import 'table_geometry_gate.dart';

/// Isolated extension to the virtual pinball shooter lane.
/// Continuous floor at the crest; no change to ball or input.
class TransferLane extends SeatLane {
  final double descent;
  TransferLane({this.descent = .06}) {
    if (!descent.isFinite || descent < 0 || descent > .15) {
      throw ArgumentError('descent');
    }
  }

  V point(double x, double y, double z) {
    final h = x <= 50 ? 0.0 : -(x - 50) * descent;
    return world(V(x, y, z + h));
  }

  @override
  List<Triangle> get faces {
    final fs = super.faces
        .where((f) => f.partId.startsWith('seat-lip:'))
        .toList();
    void quad(String id, V a, V b, V c, V d, double rebound, double friction) {
      fs.add(
        Triangle('$id-a', a, b, c, rebound, friction: friction, partId: id),
      );
      fs.add(
        Triangle('$id-b', a, c, d, rebound, friction: friction, partId: id),
      );
    }

    for (final (a, b, id) in [
      (-10.0, 50.0, 'seat'),
      (50.0, 220.0, 'transfer'),
    ]) {
      quad(
        '$id-floor',
        point(a, -15, 0),
        point(b, -15, 0),
        point(b, 15, 0),
        point(a, 15, 0),
        0,
        .3,
      );
      for (final y in [-15.0, 15.0]) {
        quad(
          '$id-wall:$y',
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
  List<RouteContract> get routes => [
    RouteContract(
      'seat-to-crest',
      [point(25, 0, 10), point(49, 0, 10)],
      [
        {'seat-floor', 'transfer-floor'},
      ],
    ),
    RouteContract(
      'crest-transition',
      [point(49, 0, 10.12), point(50, 0, 10.12), point(60, 0, 10.12)],
      [
        {'seat-floor', 'transfer-floor'},
        {'seat-floor', 'transfer-floor'},
      ],
    ),
    RouteContract(
      'downhill-transfer',
      [point(60, 0, 10.1), point(200, 0, 10.1)],
      [
        {'transfer-floor'},
      ],
    ),
  ];
}
