import 'dart:math';

import 'claw_engine.dart';

/// Greifautomat 3D: Der Greifer fährt in der Breite (x) und in der Tiefe (z), man sieht abwechselnd von vorn und
/// von der Seite. Gleiche Preise und gleiche Auszahlungslogik wie der Greifautomat: Selbst perfektes Zielen bringt
/// auf lange Sicht [clawReturn] des Einsatzes zurück, egal welchen Preis man anpeilt.
const claw3dWidth = 10.0;
const claw3dDepth = 6.0;

/// Schacht vorne links: x < [claw3dChute] und z < [claw3dChute].
const claw3dChute = 1.8;

/// So weit (in Breite und Tiefe zusammen) darf der Greifer neben der Preismitte sitzen und noch greifen.
const claw3dReach = 0.6;

/// Ruheplatz des Greifers über dem Schacht.
const claw3dRestX = claw3dChute / 2;
const claw3dRestZ = claw3dChute / 2;

bool inClaw3dChute(double x, double z, [double margin = 0]) => x < claw3dChute + margin && z < claw3dChute + margin;

class Prize3d {
  Prize3d(this.kind, this.x, this.z, this.layer);
  final int kind;
  double x;
  double z;

  /// 0 unten, 1 oben aufliegend.
  final int layer;
  PrizeKind get info => prizeKinds[kind];
}

class Claw3dResult {
  const Claw3dResult({required this.prize, required this.grabbed, required this.won, required this.dropAt, required this.quality});
  final Prize3d? prize;
  final bool grabbed;
  final bool won;

  /// Anteil des Rückwegs (0 … 1), an dem der Preis herausrutscht.
  final double dropAt;

  /// Zielgenauigkeit 0 … 1.
  final double quality;
}

class Claw3dMachine {
  Claw3dMachine({Random? rng}) : _rng = rng ?? Random.secure() {
    while (prizes.length < 20) {
      _addPrize();
    }
  }

  final Random _rng;
  final List<Prize3d> prizes = [];

  int _pickKind() {
    var v = _rng.nextInt(prizeWeights.reduce((a, b) => a + b));
    for (var i = 0; i < prizeWeights.length; i++) {
      if (v < prizeWeights[i]) return i;
      v -= prizeWeights[i];
    }
    return 0;
  }

  (double, double) _spot() {
    while (true) {
      final x = 0.8 + _rng.nextDouble() * (claw3dWidth - 1.6);
      final z = 0.8 + _rng.nextDouble() * (claw3dDepth - 1.6);
      if (!inClaw3dChute(x, z, 0.7)) return (x, z);
    }
  }

  void _addPrize() {
    final bottom = prizes.where((p) => p.layer == 0).length;
    final layer = bottom < 13 ? 0 : 1;
    for (var tries = 0; tries < 80; tries++) {
      final (x, z) = _spot();
      if (prizes.where((p) => p.layer == layer).every((p) => _dist(p.x - x, p.z - z) > 1.15)) {
        prizes.add(Prize3d(_pickKind(), x, z, layer));
        return;
      }
    }
    final (x, z) = _spot();
    prizes.add(Prize3d(_pickKind(), x, z, layer));
  }

  static double _dist(double dx, double dz) => sqrt(dx * dx + dz * dz);

  /// Preis unter dem Greifer: oben aufliegende zuerst, sonst der nächste unten.
  Prize3d? prizeAt(double x, double z) {
    for (final layer in [1, 0]) {
      Prize3d? best;
      var bestD = double.infinity;
      for (final p in prizes.where((p) => p.layer == layer)) {
        final d = _dist(p.x - x, p.z - z);
        if (d < claw3dReach && d < bestD) {
          best = p;
          bestD = d;
        }
      }
      if (best != null) return best;
    }
    return null;
  }

  /// Zielgenauigkeit für Preis [p] bei Greiferstellung [x], [z].
  static double qualityFor(Prize3d p, double x, double z) {
    final d = _dist(p.x - x, p.z - z) / claw3dReach;
    return (1 - d * d).clamp(0.0, 1.0);
  }

  /// Greift bei [x], [z].
  Claw3dResult grab(double x, double z) {
    final p = prizeAt(x, z);
    if (p == null) return const Claw3dResult(prize: null, grabbed: false, won: false, dropAt: 0, quality: 0);
    final quality = qualityFor(p, x, z);
    final win = _rng.nextDouble() < ClawMachine.holdChance(p.info, quality);
    final grabbed = win || _rng.nextDouble() < 0.6;
    final dropAt = win ? 1.0 : (grabbed ? 0.15 + _rng.nextDouble() * 0.7 : 0.0);
    if (win) {
      prizes.remove(p);
      _addPrize();
    }
    return Claw3dResult(prize: p, grabbed: grabbed, won: win, dropAt: dropAt, quality: quality);
  }

  /// Ein herausgefallener Preis ist bei [x], [z] gelandet: bleibt in der Kiste und außerhalb des Schachts.
  void settle(Prize3d p, double x, double z) {
    final w = p.info.width / 2;
    var nx = x.clamp(w, claw3dWidth - w), nz = z.clamp(w, claw3dDepth - w);
    if (inClaw3dChute(nx, nz, w)) {
      // an die nähere Schachtkante schieben
      if (claw3dChute + w - nx < claw3dChute + w - nz) {
        nx = claw3dChute + w;
      } else {
        nz = claw3dChute + w;
      }
    }
    p.x = nx;
    p.z = nz;
  }
}
