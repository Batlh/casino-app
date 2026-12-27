import 'curved_lane_r50.dart';

/// Only changes tessellation of the virtual channel, not the solver.
class ResolvedCurve extends CurvedLane {
  final int spacing;
  ResolvedCurve({super.bend = 0.005, super.descent, this.spacing = 10}) {
    if (spacing < 5 || spacing > 40) throw ArgumentError('spacing');
  }
  @override
  List<double> get stations => [
    -10,
    50,
    60,
    for (var x = 60 + spacing; x < 220; x += spacing) x.toDouble(),
    220,
  ];
}
