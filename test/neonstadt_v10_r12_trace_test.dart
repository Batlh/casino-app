import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/pinball/pinball_table.dart';
import 'neonstadt_v10_r07_test.dart' as r07;

void main() {
  test('R12C: Fälle „nach 4 s noch in Bewegung“ über 12 s verfolgen', () {
    for (final c in [('R12C', true, 4), ('R12C', false, 4), ('R12C', false, 208), ('R11A', true, 4), ('R11A', false, 208)]) {
      final spec = r07.variant(c.$1);
      final rng = Random(700 + c.$3);
      final speed = 1.5 + rng.nextDouble() * 3, along = rng.nextDouble() * 1.2;
      final t = r07.inlaneFeed(spec, c.$2, speed, along, c.$3);
      t.press(left: c.$2, down: true);
      final out = <String>[];
      var calm = 0.0;
      for (var i = 0; i < 12 / r07.dt; i++) {
        t.step(r07.dt);
        t.events.clear();
        final p = t.ball;
        if (p == null || t.ballInLane || p.y > 16.0) {
          out.add('${(i * r07.dt).toStringAsFixed(2)} verloren');
          break;
        }
        calm = t.ballSpeed < 0.3 ? calm + r07.dt : 0;
        if (i % 12 == 0) out.add('${(i * r07.dt).toStringAsFixed(2)}:(${p.x.toStringAsFixed(3)},${p.y.toStringAsFixed(3)}) v${t.ballSpeed.toStringAsFixed(2)}');
        if (calm >= 0.5) {
          out.add('${(i * r07.dt).toStringAsFixed(2)} Halt bei (${p.x.toStringAsFixed(3)}, ${p.y.toStringAsFixed(3)})');
          break;
        }
      }
      print('TR|${c.$1} ${c.$2 ? 'L' : 'R'} k${c.$3}: ${out.join(' ')}');
    }
  });
}
