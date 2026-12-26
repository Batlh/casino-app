// Verbatim geometry factory extract from e3e30b3 test/neonstadt_v10_r07_test.dart (reference-only).
import 'package:gluckspfennig/games/pinball/neonstadt_v10.dart';
import 'package:gluckspfennig/games/pinball/pinball_layout.dart';
const base = neonstadtV10Table;
/// R07 = Kontrolle; R09B = Führung R09B; R10A/B = R09B plus neuer L_A-Endpfad. Basis R06 (R05B-K ohne B-Taschen, R_A tangential).
final variantsR07 = <String, (List<WallSpec>, List<RampSpec>)>{
  // Ab 07.12.2026: R17A+DachO4 = Arbeitsbasis, R13A+DachO4 = eingefrorene Kontrolle (vorherige Arbeitsbasis)
  'R17A+DachO4': (neonV10ArbeitsbasisGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
  'R13A+DachO4': (neonV10KontrolleGuideWalls, const [neonV10R10ARampLA, neonV10R11ARampLB]),
};

bool _isOldTrenner(WallSpec w) => w.points.length == 5 && w.points.first.x == 4.935 && w.points.first.y == 0.7 && w.points[1].y == 0.7;
bool _isOldSchutz(WallSpec w) => w.points.length == 11 && w.points.first.x == 5.015 && w.points.first.y == 0.7 && w.points[1].x == 5.387;

/// Dacharme nach Namenszusatz: (Ersatz für alten Trenner, Ersatz für altes Schutzdreieck); null = Wand entfällt.
(WallSpec?, WallSpec?)? roofFor(String name) {
  final suffix = name.contains('+') ? name.substring(name.indexOf('+') + 1) : '';
  return switch (suffix) {
    'Dach' => (neonV10DachG2G3Trenner, neonV10DachG3Schutz),
    'DachO' => (neonV10DachG2G3Trenner, neonV10DachOSchutz),
    'DachB' => (neonV10DachG2G3Trenner, neonV10DachBSchutz),
    'DachO2' => (neonV10DachG2G3Trenner, neonV10DachO2Schutz),
    'DachO3Oben02' => (neonV10DachG2G3Trenner, neonV10DachO3Oben02Schutz),
    'DachO3Oben04' => (neonV10DachG2G3Trenner, neonV10DachO3Oben04Schutz),
    'DachO3Unten02' => (neonV10DachG2G3Trenner, neonV10DachO3Unten02Schutz),
    'DachO3Unten04' => (neonV10DachG2G3Trenner, neonV10DachO3Unten04Schutz),
    'DachO4' => (neonV10ArbeitsbasisDach, null),
    'DiagRev' => (neonV10DiagTrennerRev, neonV10DiagSchutzRev),
    'DiagO2Fuell' => (neonV10DachG2G3Trenner, neonV10DiagO2Fuell),
    _ => null,
  };
}

List<WallSpec> roofSwap(String name, WallSpec w) {
  final r = roofFor(name);
  if (r == null) return [w];
  if (_isOldTrenner(w)) return [if (r.$1 != null) r.$1!];
  if (_isOldSchutz(w)) return [if (r.$2 != null) r.$2!];
  return [w];
}
TableSpec variant(String name) {
  final (guides, extra) = variantsR07[name]!;
  final (pockets, bRamps) = neonV10BVariants['R05B-K + R_A neu']!;
  return TableSpec(
    id: base.id,
    name: base.name,
    blurb: base.blurb,
    theme: base.theme,
    walls: [
      for (final w in base.walls)
        if (!neonV10R04BPockets.contains(w) && !neonV10GuideWalls.contains(w)) ...roofSwap(name, w),
      ...pockets,
      ...guides,
    ],
    flippers: base.flippers,
    bumpers: base.bumpers,
    slings: base.slings,
    lanes: base.lanes,
    targets: base.targets,
    saucers: base.saucers,
    ramps: [for (final r in base.ramps) [...extra, ...bRamps].firstWhere((x) => x.id == r.id, orElse: () => r)],
    missions: base.missions,
    locksForMultiball: 99,
  );
}


