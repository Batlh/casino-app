import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:gluckspfennig/games/brett/brett_engine.dart';
import 'package:gluckspfennig/games/extra/netz.dart';
import 'package:gluckspfennig/games/lege/canasta_engine.dart';
import 'package:gluckspfennig/games/lege/elf_engine.dart';
import 'package:gluckspfennig/games/lege/rommee_engine.dart';
import 'package:gluckspfennig/games/stich/stich_engine.dart';

String bild(NetzSpiel g) => switch (g) {
      Domino d => '${d.haende.map((h) => h.map((x) => '${x.a}${x.b}').join(' ')).join('|')} ${d.kette.length} ${d.dran} ${d.sieger}',
      ElfSpiel e => '${e.hand.map((h) => h.map((x) => '${x.farbe}.${x.zahl}').join(' ')).join('|')} ${e.tief} ${e.hoch} ${e.dran} ${e.sieger}',
      Rommee r => '${r.hand.map((h) => h.map((x) => x.id).join(' ')).join('|')} ${r.tisch.map((m) => m.cards.map((c) => c.id)).toList()} ${r.ablage.map((c) => c.id)} ${r.stapel.length} ${r.dran} ${r.sieger}',
      Canasta c => '${c.hand.map((h) => h.map((x) => x.id).join(' ')).join('|')} ${c.teams.map((t) => t.auslagen.values.map((m) => m.map((x) => x.id)).toList())} ${c.stapel.length} ${c.dran} ${c.aus}',
      StichSpiel s => '${s.hand} ${s.stich} ${s.stiche} ${s.delta} ${s.dran} ${s.phase} ${s.titel} ${s.ergebnis}',
      _ => throw ArgumentError(g),
    };

void main() {
  final spiele = <String, NetzSpiel Function(int seed)>{
    'Domino': (s) => Domino(2 + s % 3, Random(s)),
    'Elf legen': (s) => ElfSpiel(3 + s % 2, Random(s)),
    'Rommé': (s) => Rommee(2 + s % 3, Random(s), s % 2),
    'Canasta': (s) => Canasta(Random(s), s % 4, [s * 100, 1600]),
    'Doppelkopf': (s) => Doppelkopf(Random(s), s % 4),
    'Schafkopf': (s) => Schafkopf(Random(s), s % 4),
    'Watten': (s) => Watten(Random(s), s % 4),
  };
  spiele.forEach((name, neu) {
    test('$name: Mitspieler bleibt nach jedem Zug gleich, auch über JSON', () {
      for (var seed = 1; seed <= 40; seed++) {
        final host = neu(seed), gast = neu(seed);
        var n = 0, gesendet = 0;
        while (!host.vorbei) {
          expect(++n, lessThan(2000));
          if (host is StichSpiel && host.phase == StichPhase.spiel) {
            var rief = false;
            for (var p = 0; p < 4 && !rief; p++) {
              final z = host.botZuruf(p);
              if (z != null) rief = host.rufeNr(p, host.zurufe(p).indexWhere((a) => a.wert == z));
            }
            if (!rief) host.botSchritt();
          } else {
            host.botSchritt();
          }
          for (; gesendet < host.actionLog.length; gesendet++) {
            final a = jsonDecode(jsonEncode(host.actionLog[gesendet])) as List;
            if (host is! StichSpiel) expect(gast.darfZug(gast.amZug, a), isTrue, reason: '$a');
            expect(gast.tue(a), isTrue, reason: '$name $seed: $a');
          }
          expect(bild(gast), bild(host), reason: '$name Startwert $seed, Zug $n');
          expect(gast.actionLog.length, host.actionLog.length);
        }
      }
    });
  });
}
