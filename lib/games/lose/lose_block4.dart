part of 'lose_engine.dart';

// Block 4: Glücksnummer (Ziehung am nächsten Tag), Wachsendes Feld, Kettenfall, Losheft, Risikoleiter.

/// Glücksnummer: Gewinn der Nachziehung je Anzahl richtiger Endziffern (nur die höchste Stufe zählt).
const nachziehungGewinne = {1: 300, 2: 1500, 3: 10000, 4: 100000};

/// Erwarteter Gewinn der Nachziehung je Los: genau n richtige Endziffern haben die Chance 9 zu 10^(n+1), alle vier 1 zu 10.000.
double nachziehungErwartung() => [
      for (final e in nachziehungGewinne.entries) e.value * (e.key == 4 ? 0.0001 : 0.9 / pow(10, e.key)),
    ].fold(0, (a, b) => a + b);

/// Richtige Endziffern der vierstelligen Nummer [a] gegen die gezogene Zahl [b].
int endziffern(int a, int b) {
  var n = 0;
  while (n < 4 && a % 10 == b % 10) {
    n++;
    a ~/= 10;
    b ~/= 10;
  }
  return n;
}

/// Durchschnittliche Ausschüttung eines Loses, einschließlich der Nachziehung.
double ausschuettung(RubbelSorte s) =>
    (expectedPayout(s.table) + (s.kind == RubbelKind.gluecksnummer ? nachziehungErwartung() : 0)) / s.price;

/// Spalten der beiden Felder mit Gruppen und die Mindestgröße einer Gruppe.
const gruppenSpalten = 5, gruppeAb = 4;

/// Zusammenhängende gleiche Symbole (waagerecht und senkrecht), mindestens [gruppeAb] Felder groß.
List<Set<int>> symbolGruppen(List<String> g) {
  final gesehen = <int>{};
  final out = <Set<int>>[];
  for (var i = 0; i < g.length; i++) {
    if (g[i] == 'S' || !gesehen.add(i)) continue;
    final gruppe = {i};
    final offen = [i];
    while (offen.isNotEmpty) {
      final f = offen.removeLast();
      final c = f % gruppenSpalten;
      for (final n in [if (c > 0) f - 1, if (c < gruppenSpalten - 1) f + 1, f - gruppenSpalten, f + gruppenSpalten]) {
        if (n >= 0 && n < g.length && g[n] == g[i] && gruppe.add(n)) {
          gesehen.add(n);
          offen.add(n);
        }
      }
    }
    if (gruppe.length >= gruppeAb) out.add(gruppe);
  }
  return out;
}

/// Wachsendes Feld: 3 Reihen zu Beginn, je Pfeil ('S') in einer offenen Reihe eine mehr, höchstens 7.
int offeneReihen(List<String> g) {
  var n = 3;
  while (true) {
    final p = min(7, 3 + g.take(n * gruppenSpalten).where((x) => x == 'S').length);
    if (p == n) return n;
    n = p;
  }
}

/// Kettenfall: Symbole auf dem 5 × 5-Feld.
const kettenSymbole = ['Kirsche', 'Zitrone', 'Klee', 'Herz', 'Diamant', 'Stern'];

/// Nimmt die Felder [weg] heraus, lässt die Symbole darüber nachrutschen und füllt oben mit [neu] auf.
List<String> nachrutschen(List<String> g, Set<int> weg, String Function() neu) {
  final out = List.filled(g.length, '');
  final reihen = g.length ~/ gruppenSpalten;
  for (var c = 0; c < gruppenSpalten; c++) {
    final rest = [for (var r = reihen - 1; r >= 0; r--) if (!weg.contains(r * gruppenSpalten + c)) g[r * gruppenSpalten + c]];
    for (var r = reihen - 1; r >= 0; r--) {
      final k = reihen - 1 - r;
      out[r * gruppenSpalten + c] = k < rest.length ? rest[k] : neu();
    }
  }
  return out;
}

/// Risikoleiter: höchstens so viele Stufen; zwei von drei Türen bringen das Anderthalbfache, eine verliert alles. Im Schnitt
/// bleibt der Gewinn damit gleich.
const risikoStufen = 4, risikoTueren = 3;
int risikoGewinn(int betrag) => betrag * 3 ~/ 2;

/// Die vier Seiten des Losheftes. Sie stehen nicht einzeln zum Verkauf; die Beträge sind dieselben wie beim Heft.
const _heftBetraege = [
  LosPrize.weighted(1000, 1), LosPrize.weighted(2000, 1), LosPrize.weighted(3000, 1), LosPrize.weighted(8000, 1),
  LosPrize.weighted(20000, 1), LosPrize.weighted(100000, 1), LosPrize.weighted(1000000, 1),
];
const heftSeiten = [
  RubbelSorte(id: 'heft1', name: 'Seite 1', price: 1000, land: 'Polen', kind: RubbelKind.dreiGleiche, rule: '3 gleiche Beträge gewinnen.', colors: [0xFF7C2D12, 0xFFFDBA74], table: _heftBetraege),
  RubbelSorte(id: 'heft2', name: 'Seite 2', price: 1000, land: 'Polen', kind: RubbelKind.zahlenduell, rule: 'Deine Zahl muss größer sein.', colors: [0xFF1E3A8A, 0xFFFDBA74], table: _heftBetraege),
  RubbelSorte(id: 'heft3', name: 'Seite 3', price: 1000, land: 'Polen', kind: RubbelKind.sternenreihe, rule: 'Drei Sterne in einer Reihe.', colors: [0xFF14532D, 0xFFFDBA74], table: _heftBetraege),
  RubbelSorte(id: 'heft4', name: 'Seite 4', price: 1000, land: 'Polen', kind: RubbelKind.zeilenpaar, rule: 'Links und rechts gleiches Bild.', colors: [0xFF581C87, 0xFFFDBA74], table: _heftBetraege),
];

/// Schritte, die nach dem Aufrubbeln noch ablaufen (0 = keiner).
int losSchritte(RubbelLos l) => switch (l.sorte.kind) {
      RubbelKind.kettenfall => l.bretter.length - 1,
      RubbelKind.wachsendesfeld => l.grid.length ~/ gruppenSpalten - 3,
      _ => 0,
    };

const _sorten4 = [
  RubbelSorte(
    id: 'gluecksnummer',
    name: 'Glücksnummer',
    price: 300,
    land: 'Frankreich',
    kind: RubbelKind.gluecksnummer,
    rule: '3 gleiche Beträge gewinnen sofort. Danach nimmt deine Glücksnummer noch an der Ziehung am nächsten Tag teil.',
    colors: [0xFF1E293B, 0xFF38BDF8],
    table: [
      LosPrize.weighted(300, 14000),
      LosPrize.weighted(600, 6000),
      LosPrize.weighted(1200, 2200),
      LosPrize.weighted(3000, 600),
      LosPrize.weighted(9000, 130),
      LosPrize.weighted(30000, 25),
      LosPrize.weighted(300000, 4),
    ],
  ),
  RubbelSorte(
    id: 'wachsendesfeld',
    name: 'Wachsendes Feld',
    price: 300,
    land: 'Spanien',
    kind: RubbelKind.wachsendesfeld,
    rule: '4 gleiche Symbole, die sich berühren, gewinnen den Betrag aus der Liste. Jeder Pfeil lässt das Feld um eine Reihe wachsen.',
    colors: [0xFF14532D, 0xFFA3E635],
    table: [
      LosPrize.weighted(300, 17500),
      LosPrize.weighted(600, 8500),
      LosPrize.weighted(900, 3800),
      LosPrize.weighted(2400, 1000),
      LosPrize.weighted(6000, 260),
      LosPrize.weighted(30000, 45),
      LosPrize.weighted(300000, 5),
    ],
  ),
  RubbelSorte(
    id: 'kettenfall',
    name: 'Kettenfall',
    price: 250,
    land: 'USA',
    kind: RubbelKind.kettenfall,
    rule: '4 gleiche, die sich berühren, verschwinden und neue fallen nach. Jede Kette bringt eine Gewinnstufe mehr.',
    colors: [0xFF4C1D95, 0xFFF0ABFC],
    table: [
      LosPrize.weighted(250, 18000),
      LosPrize.weighted(500, 8000),
      LosPrize.weighted(1000, 3000),
      LosPrize.weighted(2500, 900),
      LosPrize.weighted(7500, 200),
      LosPrize.weighted(25000, 40),
      LosPrize.weighted(250000, 6),
    ],
  ),
  RubbelSorte(
    id: 'losheft',
    name: 'Losheft',
    price: 1000,
    land: 'Polen',
    kind: RubbelKind.losheft,
    rule: 'Vier Seiten, vier kleine Spiele: Blättere um und rubble jede Seite frei. Alle Gewinne zählen zusammen.',
    colors: [0xFF7C2D12, 0xFFFDBA74],
    table: [
      LosPrize.weighted(1000, 17500),
      LosPrize.weighted(2000, 8500),
      LosPrize.weighted(3000, 3800),
      LosPrize.weighted(8000, 1000),
      LosPrize.weighted(20000, 260),
      LosPrize.weighted(100000, 45),
      LosPrize.weighted(1000000, 5),
    ],
  ),
  RubbelSorte(
    id: 'risikoleiter',
    name: 'Risikoleiter',
    price: 400,
    land: 'Frankreich',
    kind: RubbelKind.risikoleiter,
    rule: '3 gleiche Beträge gewinnen. Danach kannst du bis zu viermal riskieren: Zwei von drei Türen bringen das Anderthalbfache.',
    colors: [0xFF111827, 0xFFF87171],
    table: [
      LosPrize.weighted(400, 18000),
      LosPrize.weighted(800, 8000),
      LosPrize.weighted(1600, 3000),
      LosPrize.weighted(4000, 900),
      LosPrize.weighted(12000, 200),
      LosPrize.weighted(40000, 40),
      LosPrize.weighted(400000, 6),
    ],
  ),
];

/// Sechs Beträge mit genau drei gleichen beim Gewinn, sonst höchstens zwei gleichen.
RubbelLos _dreiBetraege(RubbelSorte s, int prize, Random rng, {int target = 0}) => RubbelLos(sorte: s, prize: prize, target: target, fields: [
      for (final v in _dreiZone(_betraege(s), prize > 0 ? prize : null, 6, rng)) RubbelFeld(amount: v, winning: prize > 0 && v == prize),
    ]);

final Map<RubbelKind, _Bau> _bau4 = {
  RubbelKind.gluecksnummer: (s, prize, rng) => _dreiBetraege(s, prize, rng, target: rng.nextInt(10000)),
  RubbelKind.risikoleiter: (s, prize, rng) => _dreiBetraege(s, prize, rng),
  RubbelKind.wachsendesfeld: (s, prize, rng) {
    final gut = prize > 0 ? pullSymbole[_betraege(s).indexOf(prize)] : '';
    while (true) {
      final reihen = _aus(prize > 0 ? const [3, 4, 5, 5, 6, 7] : const [3, 3, 3, 4, 4, 5, 6], rng);
      final g = [for (var i = 0; i < reihen * gruppenSpalten; i++) pullSymbole[rng.nextInt(7)]];
      for (var k = 0; k < reihen - 3; k++) {
        g[rng.nextInt((3 + k) * gruppenSpalten)] = 'S';
      }
      if (prize > 0) {
        final gruppe = {rng.nextInt(g.length)};
        for (var t = 0; t < 40 && gruppe.length < gruppeAb + rng.nextInt(2); t++) {
          final f = _aus(gruppe.toList(), rng), c = f % gruppenSpalten;
          final n = _aus([if (c > 0) f - 1, if (c < gruppenSpalten - 1) f + 1, if (f >= gruppenSpalten) f - gruppenSpalten, if (f + gruppenSpalten < g.length) f + gruppenSpalten], rng);
          if (g[n] != 'S') gruppe.add(n);
        }
        if (gruppe.any((f) => g[f] == 'S')) continue;
        for (final f in gruppe) {
          g[f] = gut;
        }
      }
      final l = RubbelLos(sorte: s, prize: prize, grid: g);
      if (offeneReihen(g) == reihen && evaluateRubbelLos(l) == prize) return l;
    }
  },
  RubbelKind.kettenfall: (s, prize, rng) {
    final ketten = prize > 0 ? _betraege(s).indexOf(prize) + 1 : 0;
    String neu() => _aus(kettenSymbole, rng);
    neuStart:
    while (true) {
      var g = [for (var i = 0; i < 25; i++) neu()];
      if (symbolGruppen(g).isEmpty == ketten > 0) continue;
      final bretter = [g];
      for (var k = 1; k <= ketten; k++) {
        final weg = {for (final x in symbolGruppen(g)) ...x};
        List<String>? naechstes;
        // So lange nachfüllen, bis das nächste Brett wieder eine Kette hat (oder am Ende keine mehr)
        for (var t = 0; t < 400 && naechstes == null; t++) {
          final n = nachrutschen(g, weg, neu);
          if (symbolGruppen(n).isEmpty == (k == ketten)) naechstes = n;
        }
        if (naechstes == null) continue neuStart;
        g = naechstes;
        bretter.add(g);
      }
      return RubbelLos(sorte: s, prize: prize, bretter: bretter);
    }
  },
  RubbelKind.losheft: (s, prize, rng) {
    final win = _plaetze(s, prize, heftSeiten.length, rng, teile: 4);
    return RubbelLos(sorte: s, prize: prize, seiten: [
      for (final (i, x) in heftSeiten.indexed) makeRubbelLosFor(x, win[i] ?? 0, rng),
    ]);
  },
};

final Map<RubbelKind, List<int> Function(RubbelLos)> _treffer4 = {};

int _dreiWert(RubbelLos l) => _dreiGleicheIn([for (final f in l.fields) f.amount]);

final Map<RubbelKind, int Function(RubbelLos)> _wert4 = {
  RubbelKind.gluecksnummer: _dreiWert,
  RubbelKind.risikoleiter: _dreiWert,
  RubbelKind.wachsendesfeld: (l) {
    final offen = l.grid.take(offeneReihen(l.grid) * gruppenSpalten).toList();
    return symbolGruppen(offen).fold(0, (a, g) => a + _betraege(l.sorte)[pullSymbole.indexOf(offen[g.first])]);
  },
  RubbelKind.kettenfall: (l) {
    // Jedes Brett außer dem letzten muss eine Gruppe haben, das letzte keine
    for (final (i, b) in l.bretter.indexed) {
      if (symbolGruppen(b).isEmpty != (i == l.bretter.length - 1)) return -1;
    }
    return _stufeAb(l, l.bretter.length - 1, 1);
  },
  RubbelKind.losheft: (l) => l.seiten.fold(0, (a, x) => a + evaluateRubbelLos(x)),
};
