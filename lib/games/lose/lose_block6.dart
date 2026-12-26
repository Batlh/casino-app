part of 'lose_engine.dart';

// Block 6: Blütenlos, Scopa-Runde, Siebeneinhalb, Zehnerfreunde, Sonnenwoche, Dartrunde, Angelglück, Alle zehne.

/// Punkte beim Siebeneinhalb, doppelt gezählt: Ass 1, 2 bis 7 wie aufgedruckt, Bildkarten ein halb.
int halbePunkte(int rang) => rang == 14 ? 2 : rang > 10 ? 1 : rang * 2;
const siebenHalbRaenge = [14, 2, 3, 4, 5, 6, 7, 11, 12, 13];
int halbeSumme(RubbelLos l, int hand) => halbePunkte(l.card[hand * 2]) + halbePunkte(l.card[hand * 2 + 1]);

const sonneAb = 3, kegelAb = 4;
const dartAb = 80, dartSchritt = 15;
int dartPunkte(RubbelLos l) => l.rows.fold(0, (a, r) => a + r.a * r.b);

const _sorten6 = [
  RubbelSorte(
    id: 'bluetenlos',
    name: 'Blütenlos',
    price: 50,
    land: 'Deutschland',
    kind: RubbelKind.bluetenlos,
    rule: 'Er liebt mich, er liebt mich nicht: Steht auf einem Blütenblatt JA, gewinnst du den Betrag daneben.',
    colors: [0xFF9D174D, 0xFFFDE68A],
    table: [
      LosPrize.weighted(50, 18000),
      LosPrize.weighted(100, 9000),
      LosPrize.weighted(250, 2500),
      LosPrize.weighted(500, 900),
      LosPrize.weighted(1250, 250),
      LosPrize.weighted(5000, 50),
      LosPrize.weighted(25000, 8),
    ],
  ),
  RubbelSorte(
    id: 'scoparunde',
    name: 'Scopa-Runde',
    price: 250,
    land: 'Italien',
    kind: RubbelKind.scoparunde,
    rule: 'Ergeben deine beiden Karten zusammen genau die Tischkarte, gewinnst du die Runde. Das Ass zählt 1.',
    colors: [0xFF14532D, 0xFFF87171],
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
    id: 'siebeneinhalb',
    name: 'Siebeneinhalb',
    price: 300,
    land: 'Spanien',
    kind: RubbelKind.siebeneinhalb,
    rule: 'Bildkarten zählen ein halb. Hast du mehr als die Bank, aber höchstens siebeneinhalb, gewinnst du den Betrag.',
    colors: [0xFF7F1D1D, 0xFFFBBF24],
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
    id: 'zehnerfreunde',
    name: 'Zehnerfreunde',
    price: 150,
    land: 'China',
    kind: RubbelKind.zehnerfreunde,
    rule: 'Zehn Runden: Ergeben beide Zahlen zusammen genau 10, gewinnst du den Betrag. Gewinne zählen zusammen.',
    colors: [0xFFB91C1C, 0xFFFCD34D],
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
    id: 'sonnenwoche',
    name: 'Sonnenwoche',
    price: 100,
    land: 'Japan',
    kind: RubbelKind.sonnenwoche,
    rule: 'Das Wetter für eine Woche: Ab 3 Sonnentagen gewinnst du, jeder weitere bringt eine Stufe mehr.',
    colors: [0xFF0369A1, 0xFFFEF08A],
    table: [
      LosPrize.weighted(100, 19000),
      LosPrize.weighted(200, 9000),
      LosPrize.weighted(500, 3000),
      LosPrize.weighted(2000, 700),
      LosPrize.weighted(50000, 14),
    ],
  ),
  RubbelSorte(
    id: 'dartrunde',
    name: 'Dartrunde',
    price: 200,
    land: 'Japan',
    kind: RubbelKind.dartrunde,
    rule: 'Drei Pfeile auf die Scheibe: Ab 80 Punkten gewinnst du, alle 15 Punkte eine Stufe mehr.',
    colors: [0xFF1F2937, 0xFFEF4444],
    table: [
      LosPrize.weighted(200, 17500),
      LosPrize.weighted(400, 8500),
      LosPrize.weighted(600, 3800),
      LosPrize.weighted(1600, 1000),
      LosPrize.weighted(4000, 260),
      LosPrize.weighted(20000, 45),
      LosPrize.weighted(200000, 5),
    ],
  ),
  RubbelSorte(
    id: 'angelglueck',
    name: 'Angelglück',
    price: 100,
    land: 'Japan',
    kind: RubbelKind.angelglueck,
    rule: 'Fünf Angeln: Hängt ein Fisch am Haken, gewinnst du seinen Betrag. Alte Stiefel zahlen nichts.',
    colors: [0xFF075985, 0xFF7DD3FC],
    table: [
      LosPrize.weighted(100, 18000),
      LosPrize.weighted(200, 9000),
      LosPrize.weighted(500, 2500),
      LosPrize.weighted(1000, 900),
      LosPrize.weighted(2500, 250),
      LosPrize.weighted(10000, 50),
      LosPrize.weighted(50000, 8),
    ],
  ),
  RubbelSorte(
    id: 'allezehne',
    name: 'Alle zehne',
    price: 150,
    land: 'Japan',
    kind: RubbelKind.allezehne,
    rule: 'Zähl die umgefallenen Kegel: Ab 4 gewinnst du, jeder weitere bringt eine Stufe mehr.',
    colors: [0xFF78350F, 0xFFFCD34D],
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
];

final Map<RubbelKind, _Bau> _bau6 = {
  RubbelKind.bluetenlos: (s, prize, rng) {
    final win = _plaetze(s, prize, 8, rng);
    return RubbelLos(sorte: s, prize: prize, rows: [for (final (i, r) in _zeilen(s, 8, win, rng).indexed) RubbelZeile(win.containsKey(i) ? 1 : 0, 0, r.amount)]);
  },
  RubbelKind.scoparunde: (s, prize, rng) {
    final win = _plaetze(s, prize, 5, rng);
    return RubbelLos(sorte: s, prize: prize, rows: _zeilen(s, 5, win, rng), card: [
      for (var i = 0; i < 5; i++)
        ...() {
          while (true) {
            final a = 1 + rng.nextInt(8), b = 1 + rng.nextInt(8), t = 3 + rng.nextInt(8);
            if ((a + b == t) == win.containsKey(i)) return [t, a, b];
          }
        }(),
    ]);
  },
  RubbelKind.siebeneinhalb: (s, prize, rng) {
    final win = _plaetze(s, prize, 4, rng);
    (int, int) hand(bool Function(int) ok) {
      while (true) {
        final a = _aus(siebenHalbRaenge, rng), b = _aus(siebenHalbRaenge, rng);
        if (ok(halbePunkte(a) + halbePunkte(b))) return (a, b);
      }
    }

    final bank = hand((p) => p >= 8 && p <= 13);
    final bp = halbePunkte(bank.$1) + halbePunkte(bank.$2);
    return RubbelLos(sorte: s, prize: prize, rows: _zeilen(s, 4, win, rng), card: [
      bank.$1,
      bank.$2,
      for (var i = 0; i < 4; i++)
        ...() {
          final h = hand((p) => (p > bp && p <= 15) == win.containsKey(i));
          return [h.$1, h.$2];
        }(),
    ]);
  },
  RubbelKind.zehnerfreunde: (s, prize, rng) {
    final win = _plaetze(s, prize, 10, rng, teile: 3);
    return RubbelLos(sorte: s, prize: prize, rows: [
      for (final (i, r) in _zeilen(s, 10, win, rng).indexed)
        () {
          while (true) {
            final a = 1 + rng.nextInt(9), b = 1 + rng.nextInt(9);
            if ((a + b == 10) == win.containsKey(i)) return RubbelZeile(a, b, r.amount);
          }
        }(),
    ]);
  },
  RubbelKind.sonnenwoche: (s, prize, rng) {
    final n = prize > 0 ? sonneAb + _betraege(s).indexOf(prize) : rng.nextInt(sonneAb);
    return RubbelLos(sorte: s, prize: prize, grid: [for (var i = 0; i < 7; i++) i < n ? 'Sonne' : _aus(const ['Wolke', 'Regen'], rng)]..shuffle(rng));
  },
  RubbelKind.dartrunde: (s, prize, rng) {
    final stufe = _betraege(s).indexOf(prize);
    while (true) {
      final l = RubbelLos(sorte: s, prize: prize, rows: [
        for (var i = 0; i < 3; i++)
          stufe >= 4 ? RubbelZeile(15 + rng.nextInt(6), 2 + rng.nextInt(2), 0) : RubbelZeile(1 + rng.nextInt(20), _aus(const [1, 1, 1, 2, 3], rng), 0),
      ]);
      if (evaluateRubbelLos(l) == prize) return l;
    }
  },
  RubbelKind.angelglueck: (s, prize, rng) {
    final win = _plaetze(s, prize, 5, rng);
    return RubbelLos(sorte: s, prize: prize, rows: _zeilen(s, 5, win, rng), grid: [
      for (var i = 0; i < 5; i++) win.containsKey(i) ? 'Fisch' : _aus(const ['Stiefel', 'Stiefel', 'Anker', ''], rng),
    ]);
  },
  RubbelKind.allezehne: (s, prize, rng) {
    final n = prize > 0 ? kegelAb + _betraege(s).indexOf(prize) : rng.nextInt(kegelAb);
    return RubbelLos(sorte: s, prize: prize, calls: [for (var i = 0; i < 10; i++) i < n ? 1 : 0]..shuffle(rng));
  },
};

final Map<RubbelKind, List<int> Function(RubbelLos)> _treffer6 = {
  RubbelKind.bluetenlos: (l) => _wo(8, (i) => l.rows[i].a == 1),
  RubbelKind.scoparunde: (l) => _wo(5, (i) => l.card[i * 3 + 1] + l.card[i * 3 + 2] == l.card[i * 3]),
  RubbelKind.siebeneinhalb: (l) => _wo(4, (i) => halbeSumme(l, i + 1) > halbeSumme(l, 0) && halbeSumme(l, i + 1) <= 15),
  RubbelKind.zehnerfreunde: (l) => _wo(10, (i) => l.rows[i].a + l.rows[i].b == 10),
  RubbelKind.sonnenwoche: (l) => _wo(7, (i) => l.grid[i] == 'Sonne'),
  RubbelKind.angelglueck: (l) => _wo(5, (i) => l.grid[i] == 'Fisch'),
  RubbelKind.allezehne: (l) => _wo(10, (i) => l.calls[i] == 1),
};

final Map<RubbelKind, int Function(RubbelLos)> _wert6 = {
  RubbelKind.sonnenwoche: (l) => _stufeAb(l, weltTreffer(l).length, sonneAb),
  RubbelKind.allezehne: (l) => _stufeAb(l, weltTreffer(l).length, kegelAb),
  RubbelKind.dartrunde: (l) => dartPunkte(l) < dartAb ? 0 : _stufeAb(l, (dartPunkte(l) - dartAb) ~/ dartSchritt, 0),
};
