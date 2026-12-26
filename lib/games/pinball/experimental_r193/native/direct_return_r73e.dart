import 'dart:math' as m;

import 'spatial.dart';
import 'upper_join_r53.dart';
import 'compact_tray_r73c.dart';
import 'aperture_r70.dart';

class DirectReturn extends CompactTrayR73C {
  final double wide, bank, throat;
  DirectReturn(
    JoinedUpper l, {
    this.wide = 190,
    this.bank = .10,
    this.throat = 30,
  }) : super(l);
  @override
  List<Triangle> route() {
    final fs = <Triangle>[];
    // Broad open catch trough, no hole/step/drop at the throat. Smooth
    // width and crossfall; the deck itself is a continuous shared-vertex mesh.
    final cs = <V>[], ds = <V>[], widths = <double>[], depths = <double>[];
    // Start behind all actual drain states. The plane progresses toward
    // +Y and catches the incoming ball within the broad lane.
    for (var i = 0; i <= 22; i++) {
      final t = i / 22, x = 740 - 440 * t;
      final k = ((t - .65) / .35).clamp(0.0, 1.0);
      final w =
          throat +
          (wide - throat) * (1 - k * k * k * (10 - 15 * k + 6 * k * k));
      cs.add(V(x, 8, -78 - 101 * t));
      ds.add(const V(-1, 0, 0));
      widths.add(w);
      depths.add(bank * w);
    }
    final a = const V(300, 8, 0),
        b = const V(105, 8, 0),
        c = xy(end) - finalHead * 95,
        d = xy(end);
    // Cubic merges tangentially with catcher and aperture.
    for (var i = 1; i <= 45; i++) {
      final t = i / 45,
          u = 1 - t,
          pos =
              a * (u * u * u) +
              b * (3 * u * u * t) +
              c * (3 * u * t * t) +
              d * (t * t * t);
      final dir =
          ((b - a) * (3 * u * u) +
                  (c - b) * (6 * u * t) +
                  (d - c) * (3 * t * t))
              .unit;
      cs.add(V(pos.x, pos.y, -179 + (end.z + 179) * t));
      ds.add(dir);
      widths.add(throat + (ApertureLayout.half - throat) * m.pow(t, 5));
      depths.add(bank * throat * (1 - t));
    }
    final left = <V>[], right = <V>[];
    for (var i = 0; i < cs.length; i++) {
      final s = side(ds[i]);
      left.add(cs[i] + s * widths[i] + V(0, 0, depths[i]));
      right.add(cs[i] - s * widths[i] + V(0, 0, depths[i]));
    }
    final pa =
            aperture.mapped(ApertureLayout.u1, -ApertureLayout.half) +
            V(0, 0, -stroke),
        pb =
            aperture.mapped(ApertureLayout.u1, ApertureLayout.half) +
            V(0, 0, -stroke);
    if ((left.last - pa).length < (left.last - pb).length) {
      left[left.length - 1] = pa;
      right[right.length - 1] = pb;
    } else {
      left[left.length - 1] = pb;
      right[right.length - 1] = pa;
    }
    const up = V(0, 0, 45);
    for (var i = 0; i < cs.length - 1; i++) {
      quad(
        fs,
        'direct:floor:$i',
        left[i],
        right[i],
        right[i + 1],
        left[i + 1],
        mu: i < 22 ? .20 : 0,
      );
      quad(
        fs,
        'direct:wallL:$i',
        left[i],
        left[i + 1],
        left[i + 1] + up,
        left[i] + up,
        mu: i < 22 ? 0 : .15,
      );
      quad(
        fs,
        'direct:wallR:$i',
        right[i],
        right[i] + up,
        right[i + 1] + up,
        right[i + 1],
        mu: i < 22 ? 0 : .15,
      );
    }
    quad(
      fs,
      'direct:rear',
      left.first,
      left.first + up,
      right.first + up,
      right.first,
      mu: 0,
    );
    return fs;
  }
}
