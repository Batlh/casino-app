part of 'lose_engine.dart';

// Block 8: Kirschenreihe, Bildhälften, Gute Nachbarn, Malgenommen, Klee-Vierer, Farbdrilling, Pokerblatt.

const malAb = 40, malSchritt = 15;
int malErgebnis(RubbelLos l) => l.card.fold(0, (a, b) => a + b) * l.target;

/// Gute Nachbarn: Felder (4 Spalten, 3 Zeilen), die ein gleiches Bild direkt daneben oder darunter haben, samt dem Nachbarn.
Set<int> nachbarPaare(List<String> g) => {
      for (var i = 0; i < g.length; i++)
        for (final n in [if (i % 4 < 3) i + 1, if (i + 4 < g.length) i + 4])
          if (g[i] == g[n]) ...[i, n],
    };

/// Klee-Vierer: mögliche Glückssymbole.
const kleeSymbole = ['Herz', 'Sonne', 'Stern', 'Glocke', 'Krone', 'Fisch', 'Pilz'];

/// Pokerblatt: Gewinnstufe des Blatts, −1 ohne Paar. Alles über dem Vierling zählt wie ein Vierling.
int pokerStufe(List<int> karten) => min(6, evaluateFive([for (final k in karten) pokerKarte(k)]).category.index - 1);

const _sorten8 = [
  RubbelSorte(
    id: 'dreifachkirsche',
    name: 'Kirschenreihe',
    price: 150,
    land: 'Griechenland',
    kind: RubbelKind.dreifachkirsche,
    rule: '3 gleiche Symbole in einer Reihe gewinnen ihren Betrag. 3 Kirschen gewinnen immer den dreifachen Lospreis.',
    colors: [0xFF1D4ED8, 0xFFFCA5A5],
    table: [
      LosPrize.weighted(150, 17500),
      LosPrize.weighted(300, 8500),
      LosPrize.weighted(450, 3800),
      LosPrize.weighted(1200, 1000),
      LosPrize.weighted(3000, 260),
      LosPrize.weighted(15000, 45),
      LosPrize.weighted(150000, 5),
    ],
  ),
  RubbelSorte(
    id: 'bildhaelften',
    name: 'Bildhälften',
    price: 150,
    land: 'Japan',
    kind: RubbelKind.bildhaelften,
    rule: 'Passen linke und rechte Bildhälfte zusammen, gewinnst du den Betrag darunter. Gewinne zählen zusammen.',
    colors: [0xFF6B21A8, 0xFFFDE047],
    table: [
      LosPrize.weighted(150, 18000),
      LosPrize.weighted(300, 9000),
      LosPrize.weighted(750, 2500),
      LosPrize.weighted(1500, 900),
      LosPrize.weighted(3750, 250),
      LosPrize.weighted(15000, 50),
      LosPrize.weighted(75000, 8),
    ],
  ),
  RubbelSorte(
    id: 'nachbarn',
    name: 'Gute Nachbarn',
    price: 100,
    land: 'Japan',
    kind: RubbelKind.nachbarn,
    rule: 'Liegen irgendwo zwei gleiche Bilder direkt neben- oder untereinander, gewinnst du den Losgewinn.',
    colors: [0xFFBE123C, 0xFFFED7AA],
    table: [
      LosPrize.weighted(100, 17500),
      LosPrize.weighted(200, 8500),
      LosPrize.weighted(300, 3800),
      LosPrize.weighted(800, 1000),
      LosPrize.weighted(2000, 260),
      LosPrize.weighted(10000, 45),
      LosPrize.weighted(100000, 5),
    ],
  ),
  RubbelSorte(
    id: 'malgenommen',
    name: 'Malgenommen',
    price: 150,
    land: 'Japan',
    kind: RubbelKind.malgenommen,
    rule: 'Zähl die fünf Zahlen zusammen und nimm sie mit dem Faktor mal. Ab 40 gewinnst du, alle 15 eine Stufe mehr.',
    colors: [0xFF3730A3, 0xFF6EE7B7],
    table: [
      LosPrize.weighted(150, 18000),
      LosPrize.weighted(300, 8000),
      LosPrize.weighted(600, 3000),
      LosPrize.weighted(1500, 900),
      LosPrize.weighted(4500, 200),
      LosPrize.weighted(15000, 40),
      LosPrize.weighted(150000, 6),
    ],
  ),
  RubbelSorte(
    id: 'kleevierer',
    name: 'Klee-Vierer',
    price: 100,
    land: 'Niederlande',
    kind: RubbelKind.kleevierer,
    rule: 'Ist auf einem Kleeblatt das Glückssymbol aus der Mitte, gewinnst du den Betrag dieses Blatts.',
    colors: [0xFF14532D, 0xFFFDBA74],
    table: [
      LosPrize.weighted(100, 17500),
      LosPrize.weighted(200, 8500),
      LosPrize.weighted(300, 3800),
      LosPrize.weighted(800, 1000),
      LosPrize.weighted(2000, 260),
      LosPrize.weighted(10000, 45),
      LosPrize.weighted(100000, 5),
    ],
  ),
  RubbelSorte(
    id: 'farbdrilling',
    name: 'Farbdrilling',
    price: 150,
    land: 'Belgien',
    kind: RubbelKind.farbdrilling,
    rule: '3 gleiche Beträge gewinnen, aber nur, wenn alle drei dieselbe Farbe haben.',
    colors: [0xFF111827, 0xFFFACC15],
    table: [
      LosPrize.weighted(150, 18000),
      LosPrize.weighted(300, 9000),
      LosPrize.weighted(750, 2500),
      LosPrize.weighted(1500, 900),
      LosPrize.weighted(3750, 250),
      LosPrize.weighted(15000, 50),
      LosPrize.weighted(75000, 8),
    ],
  ),
  RubbelSorte(
    id: 'pokerblatt',
    name: 'Pokerblatt',
    price: 250,
    land: 'Taiwan',
    kind: RubbelKind.pokerblatt,
    rule: 'Fünf Karten, kein Gegner: Dein Blatt bestimmt den Gewinn, vom Paar bis zum Vierling.',
    colors: [0xFF065F46, 0xFFFCA5A5],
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
];

/// Fünf Karten mit genau der Gewinnstufe [stufe] (−1 = kein Paar). Seltene Blätter werden gezielt gelegt.
List<int> _blatt(int stufe, Random rng) {
  final raenge = [for (var i = 0; i < 13; i++) i];
  while (true) {
    raenge.shuffle(rng);
    final farben = [0, 1, 2, 3]..shuffle(rng);
    final List<int> k;
    if (stufe == 3) {
      final ab = rng.nextInt(9);
      k = [for (var i = 0; i < 5; i++) rng.nextInt(4) * 13 + ab + i];
    } else if (stufe == 4) {
      k = [for (var i = 0; i < 5; i++) farben[0] * 13 + raenge[i]];
    } else if (stufe >= 5) {
      final n = stufe == 5 ? 3 : 4;
      k = [for (var i = 0; i < n; i++) farben[i] * 13 + raenge[0], for (var i = 0; i < 5 - n; i++) rng.nextInt(4) * 13 + raenge[1]];
    } else {
      k = ([for (var i = 0; i < 52; i++) i]..shuffle(rng)).take(5).toList();
    }
    if (k.toSet().length == 5 && pokerStufe(k) == stufe) return k..shuffle(rng);
  }
}

final Map<RubbelKind, _Bau> _bau8 = {
  RubbelKind.dreifachkirsche: (s, prize, rng) {
    final win = _plaetze(s, prize, 5, rng);
    return RubbelLos(sorte: s, prize: prize, rows: _zeilen(s, 5, win, rng), grid: [
      for (var i = 0; i < 5; i++)
        ...() {
          // Drei Kirschen zahlen fest den dreifachen Lospreis, passen also nur zu genau diesem Betrag
          if (win.containsKey(i)) return List.filled(3, win[i] == 3 * s.price && rng.nextBool() ? 'Kirsche' : pullSymbole[1 + rng.nextInt(6)]);
          return _dreier(pullSymbole.sublist(0, 7), false, rng);
        }(),
    ]);
  },
  RubbelKind.bildhaelften: (s, prize, rng) {
    final win = _plaetze(s, prize, 6, rng, teile: 3);
    return RubbelLos(sorte: s, prize: prize, rows: _zeilen(s, 6, win, rng), grid: [
      for (var i = 0; i < 6; i++)
        ...() {
          final a = _aus(tafelBilder, rng);
          while (true) {
            final b = win.containsKey(i) ? a : _aus(tafelBilder, rng);
            if ((a == b) == win.containsKey(i)) return [a, b];
          }
        }(),
    ]);
  },
  RubbelKind.nachbarn: (s, prize, rng) {
    while (true) {
      final g = [for (var i = 0; i < 12; i++) tafelBilder[rng.nextInt(prize > 0 ? 14 : 10)]];
      if (nachbarPaare(g).isNotEmpty == prize > 0) return RubbelLos(sorte: s, prize: prize, grid: g, value: prize > 0 ? prize : _printedAmount(s, rng));
    }
  },
  RubbelKind.malgenommen: (s, prize, rng) {
    final stufe = _betraege(s).indexOf(prize);
    while (true) {
      final l = RubbelLos(sorte: s, prize: prize, target: 1 + rng.nextInt(5), card: [for (var i = 0; i < 5; i++) 1 + rng.nextInt(6)]);
      if ((stufe < 0 ? malErgebnis(l) < malAb : evaluateRubbelLos(l) == prize)) return l;
    }
  },
  RubbelKind.kleevierer: (s, prize, rng) {
    final win = _plaetze(s, prize, 4, rng);
    final ziel = rng.nextInt(kleeSymbole.length);
    return RubbelLos(sorte: s, prize: prize, target: ziel, rows: _zeilen(s, 4, win, rng), grid: [
      for (var i = 0; i < 4; i++) kleeSymbole[win.containsKey(i) ? ziel : (ziel + 1 + rng.nextInt(kleeSymbole.length - 1)) % kleeSymbole.length],
    ]);
  },
  RubbelKind.farbdrilling: (s, prize, rng) {
    final hit = prize > 0 ? rng.nextInt(3) : -1;
    final felder = [
      for (var f = 0; f < 3; f++)
        for (final v in _dreiZone(_betraege(s), f == hit ? prize : null, 4, rng)) RubbelFeld(number: f, amount: v, winning: f == hit && v == prize),
    ]..shuffle(rng);
    return RubbelLos(sorte: s, prize: prize, fields: felder);
  },
  RubbelKind.pokerblatt: (s, prize, rng) => RubbelLos(sorte: s, prize: prize, card: _blatt(_betraege(s).indexOf(prize), rng)),
};

final Map<RubbelKind, List<int> Function(RubbelLos)> _treffer8 = {
  RubbelKind.dreifachkirsche: (l) => _wo(5, (i) => l.grid.skip(i * 3).take(3).toSet().length == 1),
  RubbelKind.bildhaelften: (l) => _wo(6, (i) => l.grid[i * 2] == l.grid[i * 2 + 1]),
  RubbelKind.kleevierer: (l) => _wo(4, (i) => l.grid[i] == kleeSymbole[l.target]),
};

final Map<RubbelKind, int Function(RubbelLos)> _wert8 = {
  RubbelKind.dreifachkirsche: (l) => weltTreffer(l).fold(0, (a, i) => a + (l.grid[i * 3] == 'Kirsche' ? 3 * l.sorte.price : l.rows[i].amount)),
  RubbelKind.nachbarn: (l) => nachbarPaare(l.grid).isEmpty ? 0 : l.value,
  RubbelKind.malgenommen: (l) => malErgebnis(l) < malAb ? 0 : _stufeAb(l, (malErgebnis(l) - malAb) ~/ malSchritt, 0),
  RubbelKind.farbdrilling: (l) => [for (var f = 0; f < 3; f++) _dreiGleicheIn([for (final x in l.fields) if (x.number == f) x.amount])].fold(0, (a, b) => a + b),
  RubbelKind.pokerblatt: (l) => _stufeAb(l, pokerStufe(l.card), 0),
};
