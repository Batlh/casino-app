import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/lose/lose_engine.dart';
void main() => test('Tempo', () {
      final z = <(int, int, String)>[];
      for (final s in rubbelSorten) {
        for (final p in [0, ...s.table.map((p) => p.amount)]) {
          var m = 0, sum = 0;
          for (var i = 0; i < 40; i++) {
            final w = Stopwatch()..start();
            makeRubbelLosFor(s, p, Random(i + 999));
            sum += w.elapsedMicroseconds;
            m = max(m, w.elapsedMicroseconds);
          }
          z.add((m, sum ~/ 40, '${s.name} $p'));
        }
      }
      z.sort((a, b) => b.$1.compareTo(a.$1));
      for (final x in z.take(14)) {
        // ignore: avoid_print
        print('TEMPO ${x.$3}: max ${x.$1} µs, Schnitt ${x.$2} µs');
      }
    });
