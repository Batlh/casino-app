// Explicit QA-only table. Copy the already measured R17A+DachO4 variant
// from neonstadt_v10_r07_test.dart into an app-callable factory without
// moving, subdividing or reordering any fixture or ramp.
import 'neonstadt_v10.dart';
import 'pinball_layout.dart';

final neonstadtR17aQaTable = _qaTable();

TableSpec _qaTable() {
  const base = neonstadtV10Table;
  bool oldTrenner(WallSpec w) =>
      w.points.length == 5 &&
      w.points.first.x == 4.935 &&
      w.points.first.y == 0.7 &&
      w.points[1].y == 0.7;
  bool oldSchutz(WallSpec w) =>
      w.points.length == 11 &&
      w.points.first.x == 5.015 &&
      w.points.first.y == 0.7 &&
      w.points[1].x == 5.387;
  final (pockets, bRamps) = neonV10BVariants['R05B-K + R_A neu']!;
  const extra = [neonV10R10ARampLA, neonV10R11ARampLB];
  return TableSpec(
    id: base.id,
    name: base.name,
    blurb: base.blurb,
    theme: base.theme,
    walls: [
      for (final w in base.walls)
        if (!neonV10R04BPockets.contains(w) &&
            !neonV10GuideWalls.contains(w)) ...[
          if (oldTrenner(w)) neonV10ArbeitsbasisDach else if (!oldSchutz(w)) w,
        ],
      ...pockets,
      ...neonV10ArbeitsbasisGuideWalls,
    ],
    flippers: base.flippers,
    bumpers: base.bumpers,
    slings: base.slings,
    lanes: base.lanes,
    targets: base.targets,
    saucers: base.saucers,
    ramps: [
      for (final r in base.ramps)
        [...extra, ...bRamps].firstWhere((x) => x.id == r.id, orElse: () => r),
    ],
    missions: base.missions,
    locksForMultiball: 99,
  );
}
